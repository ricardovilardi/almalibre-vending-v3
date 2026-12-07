import AVFoundation; import AppKit
let a = CommandLine.arguments
let g = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[1]))); g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
let f0 = Int(a[3])!, f1 = Int(a[4])!, st = Int(a[5])!
for f in stride(from: f0, through: f1, by: st) {
  let img = try! g.copyCGImage(at: CMTime(value: CMTimeValue(f), timescale: 24), actualTime: nil)
  try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: String(format: "%@/g_%04d.png", a[2], f)))
}
