// Single-swing loop (clip forward and back, eased) like pingpong_loop, but the in-between frames are
// built with optical flow (Vision) instead of a cross-fade: both neighbours are warped to the in-between
// position, and each in-between mostly uses just one of them (short mix only at the midpoint), so a slowed-down clip shows no ghosting / "fade to the next frame".
// Usage: flow_pingpong <frames_dir> <last> <out_dir> [seg_seconds=2.5] [fps=24]   env SRC_POW as in pingpong_loop
import AppKit
import Vision

let a = CommandLine.arguments
let files = try! FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: a[1]), includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
let last = Int(a[2])!, out = URL(fileURLWithPath: a[3])
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let seg = a.count > 4 ? Double(a[4])! : 2.5, fps = a.count > 5 ? Int(a[5])! : 24
let srcPow = Double(ProcessInfo.processInfo.environment["SRC_POW"] ?? "1")!
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

struct Img { let w: Int; let h: Int; var p: [Float] }   // RGBA, top-down rows
func load(_ u: URL) -> (Img, CGImage) {
    let cg = NSBitmapImageRep(data: try! Data(contentsOf: u))!.cgImage!
    let w = cg.width, h = cg.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let c = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))   // memory rows are top-down for a bitmap context
    return (Img(w: w, h: h, p: buf.map { Float($0) }), cg)
}
let src = (0...last).map { load(files[$0]) }
let W = src[0].0.w, H = src[0].0.h

// flow V from Vision for (from -> to), resampled to W x H, as [dx, dy] per pixel in pixels
func flow(_ from: CGImage, _ to: CGImage) -> [Float] {
    let req = VNGenerateOpticalFlowRequest(targetedCGImage: to, options: [:])
    req.computationAccuracy = .veryHigh
    req.outputPixelFormat = kCVPixelFormatType_TwoComponent32Float
    try! VNImageRequestHandler(cgImage: from, options: [:]).perform([req])
    let pb = req.results!.first!.pixelBuffer
    CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
    let fw = CVPixelBufferGetWidth(pb), fh = CVPixelBufferGetHeight(pb), bpr = CVPixelBufferGetBytesPerRow(pb)
    let base = CVPixelBufferGetBaseAddress(pb)!
    let sx = Float(W) / Float(fw), sy = Float(H) / Float(fh)
    var f = [Float](repeating: 0, count: W * H * 2)
    for y in 0..<H { for x in 0..<W {
        let fx = min(fw - 1, Int(Float(x) / sx)), fy = min(fh - 1, Int(Float(y) / sy))
        let q = (base + fy * bpr).assumingMemoryBound(to: Float.self) + fx * 2
        f[(y * W + x) * 2] = q[0] * sx; f[(y * W + x) * 2 + 1] = q[1] * sy
    } }
    return f
}
func sample(_ im: Img, _ x: Float, _ y: Float, _ o: inout [Float], _ oi: Int, _ k: Float) {   // bilinear, clamped
    let xc = min(max(x, 0), Float(W - 1)), yc = min(max(y, 0), Float(H - 1))
    let x0 = Int(xc), y0 = Int(yc), x1 = min(x0 + 1, W - 1), y1 = min(y0 + 1, H - 1)
    let fx = xc - Float(x0), fy = yc - Float(y0)
    for c in 0..<4 {
        let v = (im.p[(y0 * W + x0) * 4 + c] * (1 - fx) + im.p[(y0 * W + x1) * 4 + c] * fx) * (1 - fy)
              + (im.p[(y1 * W + x0) * 4 + c] * (1 - fx) + im.p[(y1 * W + x1) * 4 + c] * fx) * fy
        o[oi + c] += v * k
    }
}
// warp im by s * V * t (backward sampling at x - s*t*V)
func warpErr(_ im: Img, _ V: [Float], _ s: Float, _ ref: Img) -> Double {
    var o = [Float](repeating: 0, count: W * H * 4); var e = 0.0
    for y in stride(from: 0, to: H, by: 2) { for x in stride(from: 0, to: W, by: 2) {
        let i = y * W + x; sample(im, Float(x) - s * V[i * 2], Float(y) - s * V[i * 2 + 1], &o, i * 4, 1)
        for c in 0..<3 { e += Double(abs(o[i * 4 + c] - ref.p[i * 4 + c])) }
    } }
    return e
}
// pick Vision's sign convention once, on the pair with the most motion (the last one)
let vTest = flow(src[last - 1].1, src[last].1)
let ePlus = warpErr(src[last - 1].0, vTest, 1, src[last].0), eMinus = warpErr(src[last - 1].0, vTest, -1, src[last].0)
let sign: Float = ePlus <= eMinus ? 1 : -1
print("flow sign \(sign) (err +: \(Int(ePlus)), -: \(Int(eMinus)))")

// F01[i]: I0(x) moves to x + F01 in I1 ; F10[i] the other way
var F01 = [[Float]](), F10 = [[Float]]()
for i in 0..<last {
    F01.append(flow(src[i].1, src[i + 1].1).map { $0 * sign })
    F10.append(flow(src[i + 1].1, src[i].1).map { $0 * sign })
}
func between(_ i0: Int, _ t: Float) -> Img {
    if t < 0.005 || i0 >= last { return src[min(i0, last)].0 }
    let A = src[i0].0, B = src[i0 + 1].0, fa = F01[i0], fb = F10[i0]
    // weight of B: 0 or 1 except in a short window around the middle (env BLEND, default 0.15) -> no double image
    let bw = Float(ProcessInfo.processInfo.environment["BLEND"] ?? "0.15")!
    let u = min(1, max(0, (t - 0.5) / max(bw, 0.001) + 0.5)), wb = u * u * (3 - 2 * u)
    var o = [Float](repeating: 0, count: W * H * 4)
    for y in 0..<H { for x in 0..<W {
        let i = y * W + x
        sample(A, Float(x) - t * fa[i * 2], Float(y) - t * fa[i * 2 + 1], &o, i * 4, 1 - wb)
        sample(B, Float(x) - (1 - t) * fb[i * 2], Float(y) - (1 - t) * fb[i * 2 + 1], &o, i * 4, wb)
    } }
    return Img(w: W, h: H, p: o)
}
func save(_ im: Img, _ k: Int) {
    var b = im.p.map { UInt8(min(255, max(0, $0.rounded()))) }
    let c = CGContext(data: &b, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
        .write(to: out.appendingPathComponent(String(format: "f_%04d.png", k)))
}
func ease(_ t: Double) -> Double { 0.5 - 0.5 * cos(.pi * t) }
let n = Int(seg * Double(fps)); var k = 0
for dir in [1.0, -1.0] { for i in 0..<n {
    let t = Double(i) / Double(n)
    let p = pow(dir > 0 ? ease(t) : 1 - ease(t), 1 / srcPow) * Double(last)
    let i0 = Int(p.rounded(.down)); save(between(i0, Float(p - Double(i0))), k); k += 1
} }
print("ok \(k) frames (\(Double(k) / Double(fps)) s)")
