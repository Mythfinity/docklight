import AppKit
let width = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:width,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
func rounded(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)
}
func grey(_ n:CGFloat) -> NSColor { NSColor(white:n,alpha:1) }
let container = rounded(80,80,864,864,198)
NSGradient(starting:grey(0.06),ending:grey(0.21))!.draw(in:container,angle:90)
container.addClip()
let glow = NSGradient(colors:[NSColor.systemMint,.cyan,.systemBlue,.systemPurple,.systemPink])!
for i in stride(from:100,through:1,by:-1) {
    NSGraphicsContext.current!.cgContext.setAlpha(0.018)
    let d = CGFloat(i)
    glow.draw(in:rounded(211-d,380-d*1.6,602+2*d,48+d*2.7,30+d),angle:0)
}
NSGraphicsContext.current!.cgContext.setAlpha(1)
glow.draw(in:rounded(211,380,602,48,22),angle:0)
NSGradient(starting:grey(0.14),ending:grey(0.55))!.draw(in:rounded(163,417,698,237,62),angle:90)
NSGradient(starting:grey(0.09),ending:grey(0.24))!.draw(in:rounded(167,421,690,194,57),angle:90)
NSColor.systemMint.setFill()
rounded(228,498,36,36,18).fill()
grey(0.04).setFill()
rounded(323,489,116,54,27).fill()
rounded(587,498,197,36,18).fill()
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
