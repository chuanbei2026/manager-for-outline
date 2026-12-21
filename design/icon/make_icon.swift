// SUPERSEDED (2026-11-21): the shipping icon is design/icon/icon-b.svg — the
// "slider" management-console design (emerald arc + three white sliders on a
// dark-green ground) the user chose. This script produced the earlier
// key-and-ring icon and is kept only for reference / history.
//
// Generates the Manager for Outline app icon.
//
// Concept: a key (an Outline "access key", the thing this app manages) whose bow
// is an open outlined ring — a nod to "Outline". Teal-to-indigo gradient ground.
//
// Build & run:
//   swiftc -O design/icon/make_icon.swift -o /tmp/make_icon
//   /tmp/make_icon design/icon/out
// Then copy out/icon-1024*.png into App/Assets.xcassets/AppIcon.appiconset/.

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
    CGColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1)
}

func makeIcon(dark: Bool, mono: Bool) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8,
                        bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    // Background gradient.
    let top: CGColor
    let bottom: CGColor
    if mono {
        top = rgb(70, 70, 70); bottom = rgb(20, 20, 20)
    } else if dark {
        top = rgb(11, 140, 134); bottom = rgb(27, 46, 138)
    } else {
        top = rgb(22, 194, 184); bottom = rgb(47, 75, 214)
    }
    let grad = CGGradient(colorsSpace: cs, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: S), end: CGPoint(x: 0, y: 0), options: [])

    // Glyph color.
    let glyph: CGColor = mono ? rgb(235, 235, 235) : rgb(255, 255, 255)
    ctx.setFillColor(glyph)
    ctx.setStrokeColor(glyph)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Soft drop shadow for depth.
    ctx.setShadow(offset: CGSize(width: 0, height: -10),
                  blur: 26,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: mono ? 0 : 0.18))

    let cx = S / 2

    // Bow: an outlined ring.
    let bowCenter = CGPoint(x: cx, y: 660)
    let bowRadius: CGFloat = 170
    let ringWidth: CGFloat = 78
    ctx.setLineWidth(ringWidth)
    ctx.addArc(center: bowCenter, radius: bowRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    // Shaft: from just under the bow down, with a rounded end.
    let shaftWidth: CGFloat = 78
    let shaftTop: CGFloat = bowCenter.y - bowRadius + ringWidth / 2 - 6
    let shaftBottom: CGFloat = 215
    let shaftRect = CGRect(x: cx - shaftWidth / 2, y: shaftBottom,
                           width: shaftWidth, height: shaftTop - shaftBottom)
    ctx.addPath(CGPath(roundedRect: shaftRect, cornerWidth: shaftWidth / 2, cornerHeight: shaftWidth / 2, transform: nil))
    ctx.fillPath()

    // Teeth: two bits on the right of the shaft near the bottom.
    let toothW: CGFloat = 80
    let toothH: CGFloat = 60
    for y in [CGFloat(300), CGFloat(392)] {
        let r = CGRect(x: cx + shaftWidth / 2 - 6, y: y, width: toothW, height: toothH)
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 20, cornerHeight: 20, transform: nil))
        ctx.fillPath()
    }

    return ctx.makeImage()!
}

func write(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Could not create \(path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(path)")
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "out"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

write(makeIcon(dark: false, mono: false), to: "\(outDir)/icon-1024.png")
write(makeIcon(dark: true, mono: false), to: "\(outDir)/icon-1024-dark.png")
write(makeIcon(dark: false, mono: true), to: "\(outDir)/icon-1024-tinted.png")
