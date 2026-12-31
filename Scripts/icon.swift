import AppKit
try FileManager.default.createDirectory(atPath:"Pillow.iconset",withIntermediateDirectories:true)
for n in [16,32,128,256,512] {
 for scale in 1...2 {
 let w=CGFloat(n*scale)
 let b=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(w),pixelsHigh:Int(w),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:b)
 NSGraphicsContext.current!.cgContext.scaleBy(x:w/1024,y:w/1024)
 let rect=NSBezierPath(roundedRect:NSRect(x:98,y:98,width:828,height:828),xRadius:191,yRadius:191)
 NSColor(calibratedRed:0.975,green:0.964,blue:0.923,alpha:1).setFill();rect.fill()
 NSColor(white:0,alpha:0.14).setStroke();rect.lineWidth=5;rect.stroke()
 ("P" as NSString).draw(at:NSPoint(x:287,y:203),withAttributes:[.font:NSFont(name:"Courier-Bold",size:635)!, .foregroundColor:NSColor(white:0.14,alpha:1)])
 NSColor(calibratedRed:0.34,green:0.47,blue:0.38,alpha:1).setFill()
 NSRect(x:695,y:328,width:22,height:390).fill()
 NSGraphicsContext.current=nil
 try b.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Pillow.iconset/icon_\(n)x\(n)\(scale==2 ? "@2x":"").png"))
 }
}
