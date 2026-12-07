import AppKit
let ENV = ProcessInfo.processInfo.environment
func p(_ k:String,_ d:Double)->Double{ Double(ENV[k] ?? "") ?? d }
var CS: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
func load(_ path:String)->(UnsafeMutablePointer<UInt8>,Int,Int){
  let img = NSImage(contentsOfFile: path)!; var r = CGRect(origin:.zero,size:img.size)
  let cg = img.cgImage(forProposedRect:&r, context:nil, hints:nil)!
  CS = cg.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
  let w = cg.width, h = cg.height; let buf = UnsafeMutablePointer<UInt8>.allocate(capacity:w*h*4)
  let ctx = CGContext(data:buf,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CS,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(cg,in:CGRect(x:0,y:0,width:w,height:h)); return (buf,w,h) }
func save(_ F:UnsafeMutablePointer<UInt8>,_ W:Int,_ H:Int,_ path:String){
  let ctx = CGContext(data:F,width:W,height:H,bitsPerComponent:8,bytesPerRow:W*4,space:CS,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path)) }
// cup-ness 0..1 (cup purple has more blue than Almita's plum)
@inline(__always) func cupW(_ r:Float,_ g:Float,_ b:Float)->Float{
  if !(r>=50 && r<=215 && g<105 && b>30 && r>1.8*g && b < r*1.1+20) {return 0}
  if ENV["NOBR"] != nil {return 1}; let q=b/max(r,1); return min(1,max(0,(q-0.47)/0.08)) }
@inline(__always) func isWhite(_ r:Float,_ g:Float,_ b:Float)->Bool{ r>185 && g>150 && b>130 }
