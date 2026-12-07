// pose <framesdir> <f0> <f1> <seedx> <seedy>  -> CSV on stdout (tracks forward from f0 to f1, f1 may be < f0)
let a = CommandLine.arguments
let dir=a[1], f0=Int(a[2])!, f1=Int(a[3])!
var sx=Double(a[4])!, sy=Double(a[5])!
let R = Int(p("OPEN",9))
print("f,ok,ax,ay,phi,hw,h1,hgt,sag,clipL,clipR,left,right,top,npts")
for f in stride(from:f0, through:f1, by: f1>=f0 ? 1 : -1) {
  let (F,W,H) = load(String(format:"%@/g_%04d.png",dir,f))
  let rx0=max(0,Int(sx)-460), rx1=min(W-1,Int(sx)+460), ry0=max(0,Int(sy)-420), ry1=min(H-1,Int(sy)+380)
  func px(_ x:Int,_ y:Int)->(Float,Float,Float){ let o=(y*W+x)*4; return (Float(F[o]),Float(F[o+1]),Float(F[o+2])) }
  var M=[UInt8](repeating:0,count:W*H)
  for y in ry0...ry1 { for x in rx0...rx1 { let (r,g,b)=px(x,y); if cupW(r,g,b)>0.5 {M[y*W+x]=1} } }
  func morph(_ m:[UInt8], _ er:Bool)->[UInt8]{ var h=[UInt8](repeating:0,count:W*H), o=h
    for y in ry0...ry1 { for x in rx0...rx1 { var v:UInt8 = er ? 1:0
      for d in -R...R { let xx=x+d; let inb = xx>=rx0&&xx<=rx1; let mv:UInt8 = inb ? m[y*W+xx] : (er ? 1:0); if er && mv==0 {v=0;break}; if !er && mv==1 {v=1;break} }; h[y*W+x]=v } }
    for y in ry0...ry1 { for x in rx0...rx1 { var v:UInt8 = er ? 1:0
      for d in -R...R { let yy=y+d; let inb = yy>=ry0&&yy<=ry1; let mv:UInt8 = inb ? h[yy*W+x] : (er ? 1:0); if er && mv==0 {v=0;break}; if !er && mv==1 {v=1;break} }; o[y*W+x]=v } }
    return o }
  var B = morph(morph(M,true),false)
  // component closest to seed (by min distance of its pixels), require size
  var lab=[Int32](repeating:0,count:W*H); var cur:Int32=0; var bestD=1e18; var best:Int32 = -1; var bestN=0
  for y in ry0...ry1 { for x in rx0...rx1 { let i=y*W+x; if B[i]==1 && lab[i]==0 { cur+=1; var st=[i]; lab[i]=cur; var n=0; var sxs=0.0, sys=0.0
    while let j=st.popLast() { n+=1; let jx=j%W, jy=j/W; sxs+=Double(jx); sys+=Double(jy)
      for (dx,dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let nx=jx+dx, ny=jy+dy; if nx<rx0||nx>rx1||ny<ry0||ny>ry1 {continue}; let k=ny*W+nx; if B[k]==1&&lab[k]==0 {lab[k]=cur; st.append(k)} } }
    if n>4000 { let cxx=sxs/Double(n), cyy=sys/Double(n); let d=(cxx-sx)*(cxx-sx)+(cyy-sy)*(cyy-sy) - Double(n)*0.5; if d<bestD {bestD=d; best=cur; bestN=n} } } } }
  if best<0 { print("\(f),0"); F.deallocate(); continue }
  for i in 0..<(W*H) { B[i] = (lab[i]==best) ? 1:0 }
  var rp:[(Double,Double)]=[]; var clipL=0, clipR=0
  for y in ry0...ry1 { for x in rx0...rx1 where B[y*W+x]==1 {
    if x<=1 {clipL=1}; if x>=W-2 {clipR=1}
    if y>0 && B[(y-1)*W+x]==0 { var w=false; for d in 2...14 { if y-d>=0 { let (r,g,b)=px(x,y-d); if isWhite(r,g,b) {w=true;break} } }; if w {rp.append((Double(x),Double(y)))} } } }
  if rp.count<40 { print("\(f),0"); F.deallocate(); continue }
  let n=Double(rp.count); var mx=0.0,my=0.0; for q in rp {mx+=q.0;my+=q.1}; mx/=n; my/=n
  var sxx=0.0,sxy=0.0,syy=0.0; for q in rp { let dx=q.0-mx, dy=q.1-my; sxx+=dx*dx; sxy+=dx*dy; syy+=dy*dy }
  let phi = 0.5*atan2(2*sxy, sxx-syy); let cs=cos(phi), sn=sin(phi)
  func toL(_ x:Double,_ y:Double)->(Double,Double){ let dx=x-mx, dy=y-my; return (dx*cs+dy*sn, -dx*sn+dy*cs) }
  func toS(_ xl:Double,_ yl:Double)->(Double,Double){ (mx+xl*cs-yl*sn, my+xl*sn+yl*cs) }
  var s0=0.0,s2=0.0,s4=0.0,t0=0.0,t2=0.0
  for q in rp { let (xl,yl)=toL(q.0,q.1); let x2=xl*xl; s0+=1; s2+=x2; s4+=x2*x2; t0+=yl; t2+=yl*x2 }
  let det=s0*s4-s2*s2; let c0=(t0*s4-t2*s2)/det, c2=(s0*t2-s2*t0)/det
  var rows=[Int:(Double,Double)](); var ymaxL = -1e9
  for y in ry0...ry1 { for x in rx0...rx1 where B[y*W+x]==1 { let (xl,yl)=toL(Double(x),Double(y)); let k=Int(yl.rounded()); var e=rows[k] ?? (1e9,-1e9); e.0=min(e.0,xl); e.1=max(e.1,xl); rows[k]=e; ymaxL=max(ymaxL,yl) } }
  let topL=c0, hgt=ymaxL-topL
  var fx=[Double](),fh=[Double](),fc=[Double]()
  for (k,e) in rows { let yl=Double(k); if yl>topL+0.12*hgt && yl<ymaxL-0.25*hgt { fx.append(yl); fh.append((e.1-e.0)/2); fc.append((e.1+e.0)/2) } }
  if fx.count<10 { print("\(f),0"); F.deallocate(); continue }
  func lin(_ xs:[Double],_ ys:[Double])->(Double,Double){ let n=Double(xs.count); let mx=xs.reduce(0,+)/n, my=ys.reduce(0,+)/n; var a=0.0,b=0.0; for i in 0..<xs.count {a+=(xs[i]-mx)*(ys[i]-my); b+=(xs[i]-mx)*(xs[i]-mx)}; let s=a/max(b,1e-9); return (my-s*mx,s) }
  let (h0,h1)=lin(fx,fh), (cc0,cc1)=lin(fx,fc)
  let ylogo = topL + 0.52*hgt
  let hw = h0+h1*ylogo, cxl = cc0+cc1*ylogo
  let sag = -c2*hw*hw
  let (ax,ay) = toS(cxl, ylogo)
  let e = rows[Int(ylogo.rounded())] ?? (cxl-hw, cxl+hw)
  let (lx,_) = toS(e.0, ylogo), (rx,_) = toS(e.1, ylogo)
  let (_,ty) = toS(cxl, topL)
  print(String(format:"%d,1,%.2f,%.2f,%.4f,%.2f,%.4f,%.2f,%.2f,%d,%d,%.1f,%.1f,%.1f,%d", f, ax, ay, phi, hw, h1, hgt, sag, clipL, clipR, lx, rx, ty, rp.count))
  sx = ax; sy = ay
  F.deallocate()
}
