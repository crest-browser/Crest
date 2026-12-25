import SwiftUI

/// The outline a download's progress runs along: a circle in a square frame,
/// and a capsule in a wider one, drawn from the middle of its top edge round
/// to the right, so a trimmed outline fills from the top as a clock does.
struct BrowserDownloadProgressOutline: Shape {
    // MARK: - Actions - Drawing

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let right = CGPoint(x: rect.maxX - radius, y: rect.midY)
        let left = CGPoint(x: rect.minX + radius, y: rect.midY)
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: right.x, y: rect.minY))
        path.addArc(center: right, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: left.x, y: rect.maxY))
        path.addArc(center: left, radius: radius, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}
