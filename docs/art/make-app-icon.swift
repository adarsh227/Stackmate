// Draws the app icon: a chess rook built from the game's bricks.
// Run from the project folder after changing it:  swift docs/art/make-app-icon.swift
import AppKit

enum Style: String, CaseIterable { case light, dark, tinted }

let folder = URL(filePath: "App/Sources/Resources/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ style: Style) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255, g = CGFloat((hex >> 8) & 0xFF) / 255, b = CGFloat(hex & 0xFF) / 255
    guard style == .tinted else { return CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
    // iOS colors the tinted icon itself, so it wants shades of gray.
    let gray = min(1, 0.3 * r + 0.59 * g + 0.11 * b + 0.12)
    return CGColor(srgbRed: gray, green: gray, blue: gray, alpha: 1)
}

func draw(_ style: Style) throws {
    let size = 1024
    // The App Store rejects a main icon with transparency. The other two sit on a background iOS supplies.
    let alpha: CGImageAlphaInfo = style == .light ? .noneSkipLast : .premultipliedLast
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: alpha.rawValue) else { fatalError("no drawing context") }

    if style == .light {
        let colors = [color(0x3A5876, style), color(0x18242F, style)] as CFArray
        if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
            c.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 1024), end: CGPoint(x: 512, y: 0), options: [])
        }
    }

    func block(_ hex: UInt32, y: CGFloat, width: CGFloat, height: CGFloat, radius: CGFloat = 26, studs: Int = 0) {
        let rect = CGRect(x: 512 - width / 2, y: y, width: width, height: height)
        let shape = CGMutablePath()
        shape.addRoundedRect(in: rect, cornerWidth: radius, cornerHeight: radius)
        let studWidth: CGFloat = 118, studHeight: CGFloat = 78
        for i in 0..<studs {
            let span = width - studWidth - 2 * 18
            let x = rect.minX + 18 + span * CGFloat(i) / CGFloat(max(studs - 1, 1))
            // Reaches down into the brick, so there is no seam.
            shape.addRoundedRect(in: CGRect(x: x, y: rect.maxY - 40, width: studWidth, height: studHeight + 40),
                                 cornerWidth: 20, cornerHeight: 20)
        }
        c.saveGState()
        c.addPath(shape)
        c.clip()
        c.setFillColor(color(hex, style))
        c.fill(shape.boundingBox)
        // Shade along the bottom, as on the bricks in the game.
        c.setFillColor(CGColor(gray: 0, alpha: 0.24))
        c.fill(CGRect(x: rect.minX, y: rect.minY, width: width, height: height * 0.2))
        c.restoreGState()
    }

    block(0xF4EBD9, y: 136, width: 640, height: 150, radius: 36)
    block(0xF2B544, y: 300, width: 420, height: 122)
    block(0x3DA5D9, y: 436, width: 420, height: 122)
    block(0xE4572E, y: 572, width: 420, height: 122)
    block(0xF4EBD9, y: 708, width: 560, height: 122, studs: 3)

    guard let image = c.makeImage(),
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { fatalError("could not make the image") }
    try png.write(to: folder.appending(path: "icon-\(style.rawValue).png"))
}

for style in Style.allCases { try draw(style) }
