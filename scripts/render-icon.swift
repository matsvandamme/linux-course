#!/usr/bin/env swift
// Renders the app icon (docs/DESIGN.md §7) into App/Assets.xcassets/AppIcon.appiconset.
// A graphite rounded square on the macOS 26 icon grid with a terminal prompt: a green chevron
// and a white cursor bar, plus a soft top highlight. Run from the repository root:
//   swift scripts/render-icon.swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Draws the icon at `pixels`×`pixels`. `simplified` drops the cursor and thickens the chevron.
func render(pixels: Int, simplified: Bool) -> CGImage {
    let size = CGFloat(pixels)
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.scaleBy(x: size / 1024, y: size / 1024)

    // macOS icon grid: an 824 pt body centred on the 1024 canvas, with continuous-looking corners.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)

    // Soft drop shadow under the body, as macOS icons have.
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.35))
    context.addPath(shape)
    context.setFillColor(rgb(0x1C1C1E))
    context.fillPath()
    context.restoreGState()

    // Graphite gradient body.
    context.saveGState()
    context.addPath(shape)
    context.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                              colors: [rgb(0x3A3A3E), rgb(0x161618)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    // Glass-like highlight across the top third.
    let highlight = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                               colors: [rgb(0xFFFFFF, 0.20), rgb(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(highlight, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 640), options: [])
    context.restoreGState()

    // Inner rim for definition on dark docks.
    context.addPath(CGPath(roundedRect: body.insetBy(dx: 2, dy: 2), cornerWidth: 184, cornerHeight: 184, transform: nil))
    context.setStrokeColor(rgb(0xFFFFFF, 0.14))
    context.setLineWidth(4)
    context.strokePath()

    // The prompt: ">" chevron in the Beginner green.
    let stroke: CGFloat = simplified ? 104 : 76
    let chevron = CGMutablePath()
    if simplified {
        chevron.move(to: CGPoint(x: 330, y: 700))
        chevron.addLine(to: CGPoint(x: 600, y: 512))
        chevron.addLine(to: CGPoint(x: 330, y: 324))
    } else {
        chevron.move(to: CGPoint(x: 268, y: 660))
        chevron.addLine(to: CGPoint(x: 468, y: 512))
        chevron.addLine(to: CGPoint(x: 268, y: 364))
    }
    context.addPath(chevron)
    context.setStrokeColor(rgb(0x3DD164))
    context.setLineWidth(stroke)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.strokePath()

    // The cursor: a white bar on the baseline.
    if !simplified {
        let cursor = CGRect(x: 540, y: 330, width: 230, height: 76)
        context.addPath(CGPath(roundedRect: cursor, cornerWidth: 38, cornerHeight: 38, transform: nil))
        context.setFillColor(rgb(0xF5F5F7))
        context.fillPath()
    }
    return context.makeImage()!
}

let folder = URL(filePath: "App/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        let destination = CGImageDestinationCreateWithURL(folder.appending(path: name) as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, render(pixels: pixels, simplified: pixels <= 32), nil)
        guard CGImageDestinationFinalize(destination) else { fatalError("could not write \(name)") }
        images.append(["filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)"])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: folder.appending(path: "Contents.json"))

// A 1024 master for review (not part of the asset catalog).
let master = CGImageDestinationCreateWithURL(URL(filePath: "docs/app-icon-1024.png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(master, render(pixels: 1024, simplified: false), nil)
CGImageDestinationFinalize(master)
print("Wrote \(images.count) icon images to \(folder.path) and docs/app-icon-1024.png")
