// render <framesdir> <tex.png> <smooth.csv> <outdir> [f0 f1]
// csv: f,ax,ay,phi,hw,h1,hgt,sag,op
let a = CommandLine.arguments
let dir=a[1], outd=a[4]
let (T0,TW0,TH0) = load(a[2])
let D=4, TW=TW0/D, TH=TH0/D
var L=[Float](repeating:0,count:TW*TH)
for y in 0..<TH { for x in 0..<TW { var s:Float=0
  for j in 0..<D { for i in 0..<D { let o=((y*D+j)*TW0+(x*D+i))*4; let g=Float(T0[o+1]), al=Float(T0[o+3]); s += al<128 ? 0 : min(1,max(0,(g-30)/200)) } }
  L[y*TW+x]=s/Float(D*D) } }
let vmin=p("VMIN",420), vmax=p("VMAX",1180)
func samp(_ u:Double,_ v:Double)->Float{
  var uu=u.truncatingRemainder(dividingBy:Double(TW)); if uu<0 {uu+=Double(TW)}
  let x0=Int(floor(uu)), y0=Int(floor(v)); if y0<0||y0>=TH-1 {return 0}
  if v*Double(D)<vmin || v*Double(D)>vmax {return 0}
  let fx=Float(uu-Double(x0)), fy=Float(v-Double(y0)); let x1=(x0+1)%TW
  let a=L[y0*TW+x0], b=L[y0*TW+x1], c=L[(y0+1)*TW+x0], d=L[(y0+1)*TW+x1]
  return (a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy }
var P=[Int:[Double]]()
for line in try! String(contentsOfFile:a[3]).split(separator:"\n").dropFirst() { let c=line.split(separator:",").map{Double($0)!}; P[Int(c[0])]=Array(c[1...]) }
let uc=p("UC",1280)/Double(D), vc=p("VC",800)/Double(D)
let refL=Float(p("REFL",0.36))
let fA = a.count>6 ? Int(a[5])! : 0, fB = a.count>6 ? Int(a[6])! : 599
for f in fA...fB {
  let inp=String(format:"%@/g_%04d.png",dir,f), outp=String(format:"%@/g_%04d.png",outd,f)
  guard let q=P[f], q[7] > 0.001 else { try? FileManager.default.removeItem(atPath:outp); try! FileManager.default.copyItem(atPath:inp, toPath:outp); continue }
  let (F,W,H)=load(inp)
  let ax=q[0], ay=q[1], phi=q[2], hw=q[3], h1=q[4], hgt=q[5], sag=q[6], op=Float(q[7])
  let cs=cos(phi), sn=sin(phi)
  let pitch=asin(min(0.9,max(0,sag/hw)))
  let kH=Double(TW)/(2*Double.pi*hw), kV=kH/cos(pitch)
  // bounding box
  let ext = max(hw*1.3, hgt*1.2)
  let x0=max(0,Int(ax-ext)), x1=min(W-1,Int(ax+ext)), y0=max(0,Int(ay-ext)), y1=min(H-1,Int(ay+ext))
  for y in y0...y1 { for x in x0...x1 {
    let dx=Double(x)-ax, dy=Double(y)-ay
    let xl=dx*cs+dy*sn, yl = -dx*sn+dy*cs
    if yl < -0.55*hgt || yl > 0.5*hgt {continue}
    let hwy=hw+h1*yl; let s=xl/hwy; if abs(s)>=0.999 {continue}
    let th=asin(s), co=cos(th)
    let u=uc+th/(2*Double.pi)*Double(TW)
    let v=vc+((yl - sag*co) + sag)*kV
    var al=samp(u,v); if al<=0.002 {continue}
    let o=(y*W+x)*4; let r=Float(F[o]),g=Float(F[o+1]),b=Float(F[o+2])
    al *= Float(min(1,max(0,(0.97-abs(s))/0.1))) * cupW(r,g,b) * op
    if al<=0.002 {continue}
    let lum=(0.299*r+0.587*g+0.114*b)/255
    let shr=lum/refL
    // in shadow: keep the logo light-ish but let it go see-through, instead of darkening it away
    let t=min(1,max(0,(shr-0.45)/0.5))
    let sh = shr>=1 ? min(1.25,shr) : max(shr, 0.8+0.2*t)
    al *= 0.5+0.5*t
    let nr=min(255,246*sh), ng=min(255,240*sh), nb=min(255,232*sh)
    F[o]=UInt8(r+(nr-r)*al); F[o+1]=UInt8(g+(ng-g)*al); F[o+2]=UInt8(b+(nb-b)*al) } }
  save(F,W,H,outp); F.deallocate()
}
