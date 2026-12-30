// rec <window id> <out.mov> <seconds>: records one window at up to 60 frames a second, one pixel a point.
import AVFoundation
import AppKit
import ScreenCaptureKit
final class D: NSObject, SCRecordingOutputDelegate {
    func recordingOutput(_ o: SCRecordingOutput, didFailWithError e: Error) { print("fail \(e)"); exit(1) }
}
NSApplication.shared.setActivationPolicy(.prohibited)
let a = CommandLine.arguments
Task {
    do {
        let c = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let w = c.windows.first(where: { $0.windowID == UInt32(a[1])! }) else { print("no window"); exit(1) }
        let g = SCStreamConfiguration()
        g.width = Int(w.frame.width); g.height = Int(w.frame.height)
        g.minimumFrameInterval = CMTime(value: 1, timescale: 120); g.showsCursor = false; g.ignoreShadowsSingleWindow = true
        let s = SCStream(filter: SCContentFilter(desktopIndependentWindow: w), configuration: g, delegate: nil)
        let r = SCRecordingOutputConfiguration(); r.outputURL = URL(fileURLWithPath: a[2]); r.videoCodecType = .h264
        let d = D(); try s.addRecordingOutput(SCRecordingOutput(configuration: r, delegate: d))
        try await s.startCapture(); print("recording"); fflush(stdout)
        try await Task.sleep(for: .seconds(Double(a[3])!)); try await s.stopCapture(); try await Task.sleep(for: .seconds(1)); exit(0)
    } catch { print("error \(error)"); exit(1) }
}
RunLoop.main.run()
