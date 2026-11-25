import Foundation
import Vision
import AppKit
let args = CommandLine.arguments
let input = URL(fileURLWithPath: args[1]); let out = URL(fileURLWithPath: args[2])
guard let img = NSImage(contentsOf: input), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { exit(1) }
let req = VNRecognizeTextRequest()
req.recognitionLevel = .accurate
req.recognitionLanguages = ["es-ES"]
req.usesLanguageCorrection = false
try VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:]).perform([req])
let obs = (req.results ?? []).sorted { a, b in
  abs(a.boundingBox.midY - b.boundingBox.midY) > 0.01 ? a.boundingBox.midY > b.boundingBox.midY : a.boundingBox.minX < b.boundingBox.minX }
let text = obs.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
try text.write(to: out, atomically: true, encoding: .utf8)
