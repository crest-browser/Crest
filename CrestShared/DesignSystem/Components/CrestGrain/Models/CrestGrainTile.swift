import CoreGraphics
import SwiftUI

/// The square of grain ``CrestGrain`` repeats: light and dark specks
/// scattered from a fixed seed, drawn once for each screen scale and density
/// and kept. A speck crossing an edge is drawn again across the opposite
/// edge, so the tiles meet without a seam.
@MainActor
enum CrestGrainTile {
    // MARK: - Types

    private struct Key: Hashable {
        let scale: CGFloat
        let density: Double
    }

    // MARK: - Static Variables

    /// The side of the tile, in points.
    static let side: CGFloat = 512
    private static var tiles: [Key: CGImage] = [:]

    // MARK: - Actions - Drawing

    /// The tile for a screen of `scale` with `density` specks a square
    /// point, drawn the first time it is asked for.
    static func image(scale: CGFloat, density: Double) -> CGImage? {
        let key = Key(scale: max(1, scale), density: density)
        if let tile = tiles[key] { return tile }
        let tile = draw(key)
        tiles[key] = tile
        return tile
    }

    private static func draw(_ key: Key) -> CGImage? {
        let pixels = Int((side * key.scale).rounded())
        guard
            let context = CGContext(
                data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.scaleBy(x: key.scale, y: key.scale)
        var generator = CrestGrainGenerator(seed: 0xC2E5_7A11)
        // A single path makes Core Graphics intersect thousands of unrelated ellipses.
        // Clip at whole pixels so a speck crossing two strips is painted only once per pixel.
        let columns = key.scale.rounded() == key.scale ? 16 : 1
        let width = side / CGFloat(columns)
        let strips = (0..<columns).map { _ in (light: CGMutablePath(), dark: CGMutablePath()) }
        func add(_ speck: CGRect, light: Bool) {
            let first = max(0, Int(speck.minX / width))
            let last = min(columns - 1, Int(speck.maxX / width))
            guard first <= last else { return }
            for i in first...last {
                let path = light ? strips[i].light : strips[i].dark
                path.addEllipse(in: speck)
            }
        }
        let count = Int((side * side * key.density).rounded())
        for index in 0..<count {
            let x = generator.nextUnit() * side
            let y = generator.nextUnit() * side
            let diameter = 0.85 + generator.nextUnit() * 1.5
            let light = index.isMultiple(of: 2)
            let speck = CGRect(x: x, y: y, width: diameter, height: diameter)
            add(speck, light: light)
            if speck.maxY > side { add(speck.offsetBy(dx: 0, dy: -side), light: light) }
            if speck.maxX > side {
                add(speck.offsetBy(dx: -side, dy: 0), light: light)
                if speck.maxY > side { add(speck.offsetBy(dx: -side, dy: -side), light: light) }
            }
        }
        for (i, strip) in strips.enumerated() {
            context.saveGState()
            context.clip(to: CGRect(x: CGFloat(i) * width, y: 0, width: width, height: side))
            context.setFillColor(CGColor(gray: 1, alpha: 0.46))
            context.addPath(strip.light)
            context.fillPath()
            context.setFillColor(CGColor(gray: 0, alpha: 0.38))
            context.addPath(strip.dark)
            context.fillPath()
            context.restoreGState()
        }
        return context.makeImage()
    }
}
