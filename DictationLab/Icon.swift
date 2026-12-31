import AppKit
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels=size*scale
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
        let transform=NSAffineTransform()
        transform.scale(by:CGFloat(pixels)/1024);transform.concat()
        let shape=NSBezierPath(roundedRect:NSRect(x:88,y:88,width:848,height:848),xRadius:202,yRadius:202)
        NSGradient(starting:NSColor(srgbRed:0.20,green:0.62,blue:0.55,alpha:1),ending:NSColor(srgbRed:0.07,green:0.28,blue:0.26,alpha:1))!.draw(in:shape,angle:-70)
        for (i,h) in [92,244,430,280,515,326,140].enumerated() {
            NSColor(white:1,alpha:i == 0 || i == 6 ? 0.72 : 0.98).setFill()
            NSBezierPath(roundedRect:NSRect(x:208+i*92,y:512-h/2,width:56,height:h),xRadius:28,yRadius:28).fill()
        }
        NSGraphicsContext.current=nil
        let path=".lab/Lab.iconset/icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path))
    }
}
