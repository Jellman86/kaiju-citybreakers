// Big words at the top left of a picture: yellow letters on a cut ink edge.
import AppKit
let a = CommandLine.arguments
let (src, dst, text, font) = (a[1], a[2], a[3], a[4])
CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: font) as CFURL, .process, nil)
let rep0 = NSBitmapImageRep(data: NSImage(contentsOfFile: src)!.tiffRepresentation!)!
let (w, h) = (rep0.pixelsWide, rep0.pixelsHigh)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: w, height: h)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
rep0.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
let c = NSGraphicsContext.current!.cgContext
let size = CGFloat(h) * 0.225
let face = CTFontCreateWithName("LondrinaSolid-Black" as CFString, size, nil)
let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: face, .kern: size * 0.012]))
let path = CGMutablePath()
for run in CTLineGetGlyphRuns(line) as! [CTRun] {
  for i in 0..<CTRunGetGlyphCount(run) {
    var g = CGGlyph(); var p = CGPoint()
    CTRunGetGlyphs(run, CFRangeMake(i, 1), &g); CTRunGetPositions(run, CFRangeMake(i, 1), &p)
    if let q = CTFontCreatePathForGlyph(face, g, nil) { path.addPath(q, transform: CGAffineTransform(translationX: p.x, y: p.y)) }
  }
}
let box = path.boundingBox
c.translateBy(x: CGFloat(w) * 0.035 - box.minX, y: CGFloat(h) * 0.945 - box.maxY - size * 0.02)
c.rotate(by: 2.5 * .pi / 180)
let ink = CGColor(red: 0.07, green: 0.06, blue: 0.08, alpha: 1)
c.setLineJoin(.bevel); c.setStrokeColor(ink); c.setFillColor(ink)
c.saveGState(); c.translateBy(x: size * 0.02, y: -size * 0.035); c.setLineWidth(size * 0.2); c.addPath(path); c.drawPath(using: .fillStroke); c.restoreGState()
c.setLineWidth(size * 0.17); c.addPath(path); c.drawPath(using: .fillStroke)
c.setFillColor(CGColor(red: 1, green: 0.83, blue: 0.16, alpha: 1)); c.addPath(path); c.fillPath()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.92])!.write(to: URL(fileURLWithPath: dst))
