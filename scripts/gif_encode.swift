// PNG sequence -> looping GIF on a solid background (GIF has no soft transparency).
// Usage: gif_encode <frames_dir> <out.gif> <size> <every_nth_frame> <src_fps> <bg hex> [overlay.png]
//   every_nth_frame 2 with 24 fps sources = 12 fps GIF. overlay = optional static layer on top (e.g. the caption).
import AppKit
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
let dir = URL(fileURLWithPath: a[1]), out = URL(fileURLWithPath: a[2])
let n = Int(a[3])!, step = Int(a[4])!, fps = Double(a[5])!, hex = a[6]
let overlay = a.count > 7 ? NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: a[7])))!.cgImage : nil
func h(_ i: Int) -> CGFloat { CGFloat(Int(hex.dropFirst(i).prefix(2), radix: 16)!) / 255 }
let files = try! FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
let picked = stride(from: 0, to: files.count, by: step).map { files[$0] }
try? FileManager.default.removeItem(at: out)
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.gif.identifier as CFString, picked.count, nil)!
CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
let delay = Double(step) / fps
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
for f in picked {
    let img = NSBitmapImageRep(data: try! Data(contentsOf: f))!.cgImage!
    let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(CGColor(srgbRed: h(0), green: h(2), blue: h(4), alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: n, height: n))
    c.interpolationQuality = .high
    c.draw(img, in: CGRect(x: 0, y: 0, width: n, height: n))
    if let o = overlay { c.draw(o, in: CGRect(x: 0, y: 0, width: n, height: n)) }
    CGImageDestinationAddImage(dest, c.makeImage()!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay,
                                                                                    kCGImagePropertyGIFUnclampedDelayTime: delay]] as CFDictionary)
}
print(CGImageDestinationFinalize(dest) ? "ok \(picked.count) frames -> \(out.lastPathComponent)" : "error")
