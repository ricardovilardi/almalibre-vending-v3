import AVFoundation; import AppKit
// enc_raw <frames_dir> <out.mp4> [bitrate] [tag709]
let a = CommandLine.arguments
let files = try! FileManager.default.contentsOfDirectory(atPath: a[1]).filter{$0.hasSuffix(".png")}.sorted()
let br = a.count>3 ? Int(a[3])! : 20_000_000
let out = URL(fileURLWithPath: a[2]); try? FileManager.default.removeItem(at: out)
let W=1080, H=1920
let w = try! AVAssetWriter(outputURL: out, fileType: .mp4)
var settings:[String:Any] = [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: br, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]]
if a.count>4 { settings[AVVideoColorPropertiesKey] = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2] }
let inp = AVAssetWriterInput(mediaType: .video, outputSettings: settings); inp.expectsMediaDataInRealTime = false
let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
w.add(inp); w.startWriting(); w.startSession(atSourceTime: .zero)
for (i,f) in files.enumerated() {
  autoreleasepool {
  let img = NSImage(contentsOfFile: a[1]+"/"+f)!; var r = CGRect(x:0,y:0,width:W,height:H)
  let cg = img.cgImage(forProposedRect:&r, context:nil, hints:nil)!
  var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
  CVPixelBufferLockBaseAddress(pb!, [])
  let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: cg.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
  ctx.draw(cg, in: CGRect(x:0,y:0,width:W,height:H))
  CVPixelBufferUnlockBaseAddress(pb!, [])
  while !inp.isReadyForMoreMediaData { usleep(2000) }
  ad.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 24)) }
}
inp.markAsFinished(); let sem = DispatchSemaphore(value: 0); w.finishWriting { sem.signal() }; sem.wait(); print("ok", files.count)
