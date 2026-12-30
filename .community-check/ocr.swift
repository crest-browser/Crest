// ocr <png> <text>: the middle of the first line reading like the text, as fractions of the picture from its top left.
import AppKit
import Vision
let a = CommandLine.arguments
guard let i = NSImage(contentsOfFile: a[1])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { exit(1) }
let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.usesLanguageCorrection = false
try VNImageRequestHandler(cgImage: i).perform([r])
for o in r.results ?? [] { if let t = o.topCandidates(1).first?.string {
    if a.count < 3 { print(t, o.boundingBox) } else if t.lowercased().contains(a[2].lowercased()) { print(o.boundingBox.midX, 1 - o.boundingBox.midY); exit(0) } } }
