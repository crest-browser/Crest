import AVFoundation
import AppKit
// Stacks the top strip of the frames of a recording that differ from the one before: frames in.mov out.png x width height
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let track = try await asset.loadTracks(withMediaType: .video)[0]
let reader = try AVAssetReader(asset: asset)
let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(output); reader.startReading()
let context = CIContext(); var strips: [(Double, CGImage)] = []; var last: Data?
let (x, w, h) = (Double(a[3])!, Double(a[4])!, Double(a[5])!)
while let sample = output.copyNextSampleBuffer() {
    guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
    let image = CIImage(cvPixelBuffer: buffer); let full = image.extent
    guard let strip = context.createCGImage(image, from: CGRect(x: x, y: full.height - h, width: w, height: h)) else { continue }
    let data = strip.dataProvider!.data! as Data
    if data != last { strips.append((CMSampleBufferGetPresentationTimeStamp(sample).seconds, strip)); last = data }
}
print("frames that differ:", strips.count, strips.map { String(format: "%.3f", $0.0) }.joined(separator: " "))
let shown = Array(strips.prefix(48)); let columns = 3; let rows = (shown.count + columns - 1) / columns
let sheet = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w) * columns, pixelsHigh: Int(h + 6) * max(rows, 1), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: sheet)
for (i, s) in shown.enumerated() {
    let (c, r) = (i / max(rows, 1), i % max(rows, 1))
    NSImage(cgImage: s.1, size: NSSize(width: w, height: h)).draw(in: NSRect(x: Double(c) * w, y: Double(rows - 1 - r) * (h + 6), width: w - 6, height: h))
}
try sheet.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
