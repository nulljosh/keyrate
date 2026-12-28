// icon.swift <in.svg> <out.png> <size> [opaque]: one SVG drawn to a PNG.
import AppKit
let a = CommandLine.arguments, n = Int(a[3])!, opaque = a.count > 4
let img = NSImage(contentsOfFile: a[1])!
let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
img.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
