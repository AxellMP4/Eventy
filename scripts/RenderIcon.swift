// Run from the repository root on macOS with swift scripts/RenderIcon.swift.
import AppKit
import ImageIO

let glyph = "🦅" as NSString
let assets = "apps/ios/Sources/Assets.xcassets"
let eagle = "\(assets)/Eagle.imageset/Eagle.png"
let icons = [
    (eagle, 640),
    ("\(assets)/AppIcon.appiconset/Eventy.png", 1024),
    ("\(assets)/Emblem.imageset/Emblem.png", 256),
    ("apps/web/app/apple-icon.png", 180),
    ("apps/web/app/icon.png", 64)
]
for (path, pixels) in icons {
    let transparent = path == eagle
    let edge = CGFloat(pixels)
    let bitmap = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
        bytesPerRow: pixels * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: (transparent ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
    let context = NSGraphicsContext(cgContext: bitmap, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    if transparent {
        bitmap.clear(CGRect(x:0, y:0, width:edge, height:edge))
    } else {
        drawHalo(bitmap, edge:edge)
    }
    let font = NSFont(name: "Apple Color Emoji", size: edge * 0.79)!
    let attributes: [NSAttributedString.Key: Any] = [.font: font]
    let size = glyph.size(withAttributes: attributes)
    glyph.draw(at: CGPoint(x: (edge - size.width) / 2, y: (edge - size.height) / 2),
               withAttributes: attributes)
    NSGraphicsContext.restoreGraphicsState()
    let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(out, bitmap.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(out))
}

func drawHalo(_ bitmap: CGContext, edge: CGFloat) {
    NSColor.black.setFill()
    NSRect(x: 0, y: 0, width: edge, height: edge).fill()
    // Pastel light behind the original Apple glyph, fading to black at the edges.
    let lights: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (0.34, 0.58, 0.39, 0.86, 1.0),
        (0.61, 0.62, 0.66, 0.52, 1.0),
        (0.60, 0.36, 1.0, 0.54, 0.76),
        (0.37, 0.39, 1.0, 0.76, 0.48)
    ]
    bitmap.saveGState()
    bitmap.setBlendMode(.screen)
    for (x, y, red, green, blue) in lights {
        let gradient = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
            colorComponents: [red,green,blue,0.93, red,green,blue,0.46, red,green,blue,0],
            locations: [0,0.42,1], count: 3)!
        let center = CGPoint(x: x * edge, y: y * edge)
        bitmap.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
            endCenter: center, endRadius: edge * 0.39, options: [])
    }
    bitmap.restoreGState()
}
