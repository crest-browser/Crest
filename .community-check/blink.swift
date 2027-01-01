// blink <movie> <pictures> <name> <x,y,w,h> [<name> <x,y,w,h>]...: in each area, how often the picture goes away and comes back within 200 ms.
// "blink <movie> <pictures> frames <x,y,w,h> <from s> <to s>" saves each different picture of an area instead.
import AVFoundation
import AppKit
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1])), done = DispatchSemaphore(value: 0)
var track: AVAssetTrack!; Task { track = try? await asset.loadTracks(withMediaType: .video).first; done.signal() }; done.wait()
func rect(_ s: String) -> CGRect { let n = s.split(separator: ",").map { Double($0)! }; return CGRect(x: n[0], y: n[1], width: n[2], height: n[3]) }
let frames = a[3] == "frames"
var areas: [(String, CGRect)] = []; if frames { areas = [("frames", rect(a[4]))] } else { for i in stride(from: 3, to: a.count - 1, by: 2) { areas.append((a[i], rect(a[i + 1]))) } }
struct Shot { let time: Double, px: [UInt8], w: Int, h: Int }
var shots = [[Shot]](repeating: [], count: areas.count)
let reader = try AVAssetReader(asset: asset), out = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(out); reader.startReading(); var count = 0
func diff(_ p: Shot, _ q: Shot) -> Int { var n = 0; for i in 0..<min(p.px.count, q.px.count) where abs(Int(p.px[i]) - Int(q.px[i])) > 22 { n += 1 }; return n }
while let sample = out.copyNextSampleBuffer() {
    guard let b = CMSampleBufferGetImageBuffer(sample) else { continue }; count += 1
    CVPixelBufferLockBaseAddress(b, .readOnly); let base = CVPixelBufferGetBaseAddress(b)!.assumingMemoryBound(to: UInt8.self), row = CVPixelBufferGetBytesPerRow(b), W = CVPixelBufferGetWidth(b), H = CVPixelBufferGetHeight(b)
    for (k, area) in areas.enumerated() {
        let r = area.1.intersection(CGRect(x: 0, y: 0, width: W, height: H)); var px = [UInt8](); px.reserveCapacity(Int(r.width * r.height))
        for y in Int(r.minY)..<Int(r.maxY) { for x in Int(r.minX)..<Int(r.maxX) { let q = base + y * row + x * 4; px.append(UInt8((Int(q[0]) + 2 * Int(q[1]) + Int(q[2])) / 4)) } }
        let s = Shot(time: CMSampleBufferGetPresentationTimeStamp(sample).seconds, px: px, w: Int(r.width), h: Int(r.height))
        if let last = shots[k].last, diff(last, s) < 25 { continue }; shots[k].append(s)
    }
    CVPixelBufferUnlockBaseAddress(b, .readOnly)
}
func save(_ s: Shot, _ name: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: s.w, pixelsHigh: s.h, bitsPerSample: 8, samplesPerPixel: 1, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceWhite, bytesPerRow: s.w, bitsPerPixel: 8)!
    for i in 0..<s.px.count { rep.bitmapData![i] = s.px[i] }; try? rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(a[2])-\(name).png"))
}
for (k, area) in areas.enumerated() {
    let all = shots[k]
    if frames { let from = Double(a[5])!, to = Double(a[6])!; for s in all where s.time >= from && s.time <= to { save(s, String(format: "%.3f", s.time)) }; print("FRAMES \(a[2]) \(all.filter { $0.time >= from && $0.time <= to }.map { String(format: "%.3f", $0.time) }.joined(separator: " "))"); continue }
    var blinks = 0, i = 1, at: [String] = []
    while i < all.count - 1 {
        var found = false
        for j in i..<min(i + 6, all.count - 1) where all[j + 1].time - all[i].time < 0.2 {
            let away = diff(all[i - 1], all[i]), back = diff(all[i - 1], all[j + 1])
            if away > 150, back * 4 < away { blinks += 1; at.append(String(format: "%.2f", all[i].time)); if blinks <= 2 { save(all[i - 1], "\(area.0)-\(blinks)a"); save(all[i], "\(area.0)-\(blinks)b"); save(all[j + 1], "\(area.0)-\(blinks)c") }; i = j + 1; found = true; break }
        }
        if !found { i += 1 }
    }
    print("SAY BLINKS \((a[2] as NSString).lastPathComponent) \(area.0): \(blinks) of \(count) frames, \(all.count) changes | \(at.joined(separator: " "))")
}
