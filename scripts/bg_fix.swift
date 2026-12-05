// Match a video-derived frame sequence's background to an exact colour (the card #F5F1E8).
// The AI clips come back a few levels darker/tinted; this measures the background on the frame border
// (median of the first frame's edge pixels), scales each channel so that colour lands on the target,
// and snaps pixels within TOL levels of the target to it exactly (clean flat background in the GIF).
// Usage: bg_fix <in_dir> <out_dir> [target_hex=F5F1E8] [tol=3]
import AppKit

let a = CommandLine.arguments
let inDir = URL(fileURLWithPath: a[1]), outDir = URL(fileURLWithPath: a[2])
let hex = Int(a.count > 3 ? a[3] : "F5F1E8", radix: 16)!, tol = a.count > 4 ? Int(a[4])! : 3
let tgt = [Double((hex >> 16) & 255), Double((hex >> 8) & 255), Double(hex & 255)]
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
let files = try! FileManager.default.contentsOfDirectory(at: inDir, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
func pixels(_ u: URL) -> (Int, Int, [UInt8]) {
    let cg = NSBitmapImageRep(data: try! Data(contentsOf: u))!.cgImage!
    var b = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
    CGContext(data: &b, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: cs,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
    return (cg.width, cg.height, b)
}
// background = per-channel median of a 6 px border of the first frame
let (W, H, f0) = pixels(files[0])
var edge: [[Int]] = [[], [], []]
for y in 0..<H { for x in 0..<W where x < 6 || y < 6 || x >= W - 6 || y >= H - 6 {
    for c in 0..<3 { edge[c].append(Int(f0[(y * W + x) * 4 + c])) } } }
let bg = edge.map { Double($0.sorted()[$0.count / 2]) }
let gain = (0..<3).map { tgt[$0] / bg[$0] }
print("bg \(bg.map { Int($0) }) -> target \(tgt.map { Int($0) }), gain \(gain.map { String(format: "%.4f", $0) })")
for f in files {
    var (w, h, p) = pixels(f)
    for i in 0..<(w * h) {
        var v = (0..<3).map { min(255, Double(p[i * 4 + $0]) * gain[$0]) }
        if (0..<3).allSatisfy({ abs(v[$0] - tgt[$0]) <= Double(tol) }) { v = tgt }
        for c in 0..<3 { p[i * 4 + c] = UInt8(v[c].rounded()) }
        p[i * 4 + 3] = 255
    }
    let c = CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
        .write(to: outDir.appendingPathComponent(f.lastPathComponent))
}
print("ok \(files.count) frames")
