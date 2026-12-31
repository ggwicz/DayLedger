import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let assetCatalogPath = "DayLedger/DayLedger/Assets.xcassets"
let pluginAssetsPath = "plugins/dayledger/assets"
let diskImageBackgroundPath = "docs/assets/dmg-background.png"
let brandColorHex = "#1F3A5F"
let brandColor = CGColor(srgbRed: 31.0 / 255.0, green: 58.0 / 255.0, blue: 95.0 / 255.0, alpha: 1)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
let black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
let appIconPixelSizes = [16, 32, 64, 128, 256, 512, 1024]

struct GlyphGeometry {
  let page: CGRect
  let cornerRadius: CGFloat
  let lineWidth: CGFloat
  let marginX: CGFloat
  let ruleStartX: CGFloat
  let ruleEndX: CGFloat
  let ruleYs: [CGFloat]
  let marginStartY: CGFloat
  let marginEndY: CGFloat

  init(rect: CGRect) {
    let strokeWidth = rect.width * 0.07
    let pageRect = rect.insetBy(dx: rect.width * 0.16, dy: rect.height * 0.08)
    lineWidth = strokeWidth
    page = pageRect
    cornerRadius = rect.width * 0.1
    marginX = pageRect.minX + pageRect.width * 0.3
    ruleStartX = pageRect.minX + strokeWidth * 1.6
    ruleEndX = pageRect.maxX - strokeWidth * 1.6
    ruleYs = [1, 2, 3].map { pageRect.minY + pageRect.height * CGFloat($0) / 4 }
    marginStartY = pageRect.minY + strokeWidth * 1.6
    marginEndY = pageRect.maxY - strokeWidth * 1.6
  }
}

func makeContext(width: Int, height: Int) -> CGContext {
  CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
  CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func drawGlyph(in context: CGContext, rect: CGRect, color: CGColor) {
  let geometry = GlyphGeometry(rect: rect)
  context.saveGState()
  context.setStrokeColor(color)
  context.setLineWidth(geometry.lineWidth)
  context.setLineCap(.round)
  context.addPath(roundedPath(geometry.page, radius: geometry.cornerRadius))
  context.strokePath()
  context.move(to: CGPoint(x: geometry.marginX, y: geometry.marginStartY))
  context.addLine(to: CGPoint(x: geometry.marginX, y: geometry.marginEndY))
  for ruleY in geometry.ruleYs {
    context.move(to: CGPoint(x: geometry.ruleStartX, y: ruleY))
    context.addLine(to: CGPoint(x: geometry.ruleEndX, y: ruleY))
  }
  context.strokePath()
  context.restoreGState()
}

func drawText(
  _ text: String, in context: CGContext, centeredAt center: CGPoint, size: CGFloat, color: CGColor
) {
  let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
  let attributes: [NSAttributedString.Key: Any] = [
    NSAttributedString.Key(kCTFontAttributeName as String): font,
    NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
  ]
  let line = CTLineCreateWithAttributedString(
    NSAttributedString(string: text, attributes: attributes))
  let bounds = CTLineGetBoundsWithOptions(line, [])
  context.textPosition = CGPoint(
    x: center.x - bounds.width / 2 - bounds.minX, y: center.y - bounds.height / 2 - bounds.minY)
  CTLineDraw(line, context)
}

func drawIconBadge(in context: CGContext, rect: CGRect) {
  context.setFillColor(brandColor)
  context.addPath(roundedPath(rect, radius: rect.width * 0.225))
  context.fillPath()
  drawGlyph(
    in: context, rect: rect.insetBy(dx: rect.width * 0.18, dy: rect.height * 0.18), color: white)
}

func renderIcon(pixels: Int) -> CGImage {
  let context = makeContext(width: pixels, height: pixels)
  let side = CGFloat(pixels)
  drawIconBadge(
    in: context, rect: CGRect(x: 0, y: 0, width: side, height: side).insetBy(
      dx: side * 0.1, dy: side * 0.1))
  return context.makeImage()!
}

func renderLogo(pixels: Int) -> CGImage {
  let context = makeContext(width: pixels, height: pixels)
  let side = CGFloat(pixels)
  drawGlyph(in: context, rect: CGRect(x: 0, y: 0, width: side, height: side), color: brandColor)
  return context.makeImage()!
}

func renderMenuBarIcon(recording: Bool) -> CGImage {
  let context = makeContext(width: 45, height: 36)
  drawGlyph(in: context, rect: CGRect(x: 2, y: 1, width: 34, height: 34), color: black)
  if recording {
    context.setFillColor(black)
    context.fillEllipse(in: CGRect(x: 35, y: 26, width: 9, height: 9))
  }
  return context.makeImage()!
}

func renderDiskImageBackground() -> CGImage {
  let context = makeContext(width: 1550, height: 960)
  context.setFillColor(CGColor(srgbRed: 0.96, green: 0.96, blue: 0.95, alpha: 1))
  context.fill(CGRect(x: 0, y: 0, width: 1550, height: 960))
  drawText(
    "Drag DayLedger to Applications", in: context, centeredAt: CGPoint(x: 775, y: 790), size: 56,
    color: brandColor)
  context.setStrokeColor(brandColor)
  context.setLineWidth(10)
  context.setLineCap(.round)
  context.setLineJoin(.round)
  context.move(to: CGPoint(x: 600, y: 420))
  context.addLine(to: CGPoint(x: 950, y: 420))
  context.move(to: CGPoint(x: 910, y: 460))
  context.addLine(to: CGPoint(x: 950, y: 420))
  context.addLine(to: CGPoint(x: 910, y: 380))
  context.strokePath()
  return context.makeImage()!
}

func renderPermissionsIllustration() -> CGImage {
  let context = makeContext(width: 498, height: 306)
  context.setFillColor(CGColor(srgbRed: 0.93, green: 0.93, blue: 0.94, alpha: 1))
  context.addPath(roundedPath(CGRect(x: 0, y: 0, width: 498, height: 306), radius: 24))
  context.fillPath()
  context.setFillColor(white)
  context.addPath(roundedPath(CGRect(x: 32, y: 108, width: 434, height: 90), radius: 18))
  context.fillPath()
  drawIconBadge(in: context, rect: CGRect(x: 52, y: 125, width: 56, height: 56))
  drawText(
    "DayLedger", in: context, centeredAt: CGPoint(x: 198, y: 153), size: 30, color: black)
  context.setFillColor(CGColor(srgbRed: 0.2, green: 0.78, blue: 0.35, alpha: 1))
  context.addPath(roundedPath(CGRect(x: 374, y: 135, width: 68, height: 36), radius: 18))
  context.fillPath()
  context.setFillColor(white)
  context.fillEllipse(in: CGRect(x: 409, y: 138, width: 30, height: 30))
  return context.makeImage()!
}

func renderNoticeCard() -> CGImage {
  let context = makeContext(width: 798, height: 435)
  let gradient = CGGradient(
    colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
    colors: [
      CGColor(srgbRed: 0.96, green: 0.95, blue: 0.92, alpha: 1),
      CGColor(srgbRed: 0.86, green: 0.9, blue: 0.95, alpha: 1),
    ] as CFArray, locations: [0, 1])!
  context.drawLinearGradient(
    gradient, start: CGPoint(x: 0, y: 435), end: CGPoint(x: 798, y: 0), options: [])
  drawGlyph(
    in: context, rect: CGRect(x: 538, y: 107, width: 220, height: 220),
    color: brandColor.copy(alpha: 0.35)!)
  return context.makeImage()!
}

func pluginIconSVG(color: String) -> String {
  let side: CGFloat = 60.6875
  let geometry = GlyphGeometry(rect: CGRect(x: 0, y: 0, width: side, height: side))
  func number(_ value: CGFloat) -> String { String(format: "%.3f", Double(value)) }
  var path = "M\(number(geometry.marginX)) \(number(geometry.marginStartY))"
  path += "V\(number(geometry.marginEndY))"
  for ruleY in geometry.ruleYs {
    path += "M\(number(geometry.ruleStartX)) \(number(ruleY))H\(number(geometry.ruleEndX))"
  }
  let stroke =
    "fill=\"none\" stroke=\"\(color)\" stroke-width=\"\(number(geometry.lineWidth))\""
    + " stroke-linecap=\"round\""
  return [
    "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(side) \(side)\">",
    "  <rect x=\"\(number(geometry.page.minX))\" y=\"\(number(geometry.page.minY))\""
      + " width=\"\(number(geometry.page.width))\" height=\"\(number(geometry.page.height))\""
      + " rx=\"\(number(geometry.cornerRadius))\" \(stroke)/>",
    "  <path d=\"\(path)\" \(stroke)/>",
    "</svg>",
    "",
  ].joined(separator: "\n")
}

struct WriteFailure: Error {
  let path: String
}

func writePNG(_ image: CGImage, to url: URL) throws {
  guard
    let destination = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { throw WriteFailure(path: url.path) }
  CGImageDestinationAddImage(destination, image, nil)
  guard CGImageDestinationFinalize(destination) else { throw WriteFailure(path: url.path) }
}

func writeJSON(_ object: [String: Any], to url: URL) throws {
  var data = try JSONSerialization.data(
    withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
  data.append(0x0A)
  try data.write(to: url)
}

func writeAppIconContents(to url: URL) throws {
  let slots: [(size: Int, scale: Int)] = [
    (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1),
    (512, 2),
  ]
  let images: [[String: String]] = slots.map { slot in
    [
      "filename": "AppIcon-\(slot.size * slot.scale).png", "idiom": "mac",
      "scale": "\(slot.scale)x", "size": "\(slot.size)x\(slot.size)",
    ]
  }
  try writeJSON(["images": images, "info": ["author": "xcode", "version": 1]], to: url)
}

func writeImageSetContents(to url: URL, filename: String, scale: String, template: Bool) throws {
  let images: [[String: String]] = ["1x", "2x", "3x"].map { slot in
    slot == scale
      ? ["filename": filename, "idiom": "universal", "scale": slot]
      : ["idiom": "universal", "scale": slot]
  }
  var contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
  if template {
    contents["properties"] = ["template-rendering-intent": "template"]
  }
  try writeJSON(contents, to: url)
}

func main(arguments: [String]) -> Int32 {
  guard arguments.count == 2 else {
    print("usage: swift scripts/generate_brand_assets.swift <repository root>")
    return 1
  }
  let root = URL(fileURLWithPath: arguments[1], isDirectory: true)
  let catalog = root.appendingPathComponent(assetCatalogPath, isDirectory: true)
  let pluginAssets = root.appendingPathComponent(pluginAssetsPath, isDirectory: true)
  let diskImageBackground = root.appendingPathComponent(diskImageBackgroundPath)
  var isDirectory: ObjCBool = false
  for folder in [catalog, pluginAssets] {
    guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory),
      isDirectory.boolValue
    else {
      print("missing folder: \(folder.path)")
      return 1
    }
  }

  let imageSets: [(folder: String, filename: String, scale: String, template: Bool, image: CGImage)] =
    [
      ("DayLedgerLogo.imageset", "DayLedgerLogo.png", "1x", false, renderLogo(pixels: 99)),
      (
        "DayLedgerLogoMainApp.imageset", "DayLedgerLogoMainApp.png", "1x", false,
        renderLogo(pixels: 512)
      ),
      (
        "Favicons/DayLedgerFavicon.imageset", "DayLedgerFavicon.png", "1x", false,
        renderIcon(pixels: 32)
      ),
      (
        "MenuBarOnIcon.imageset", "MenuBarOnIcon.png", "2x", true,
        renderMenuBarIcon(recording: true)
      ),
      (
        "MenuBarOffIcon.imageset", "MenuBarOffIcon.png", "2x", true,
        renderMenuBarIcon(recording: false)
      ),
      (
        "ScreenRecordingPermissions.imageset", "ScreenRecordingPermissions.png", "1x", false,
        renderPermissionsIllustration()
      ),
      (
        "DailyBriefNoticeCard.imageset", "DailyBriefNoticeCard@2x.png", "2x", false,
        renderNoticeCard()
      ),
    ]

  do {
    let appIcon = catalog.appendingPathComponent("AppIcon.appiconset", isDirectory: true)
    try FileManager.default.createDirectory(at: appIcon, withIntermediateDirectories: true)
    for pixels in appIconPixelSizes {
      let name = "AppIcon-\(pixels).png"
      try writePNG(renderIcon(pixels: pixels), to: appIcon.appendingPathComponent(name))
      print("\(assetCatalogPath)/AppIcon.appiconset/\(name)")
    }
    try writeAppIconContents(to: appIcon.appendingPathComponent("Contents.json"))
    print("\(assetCatalogPath)/AppIcon.appiconset/Contents.json")

    for imageSet in imageSets {
      let folder = catalog.appendingPathComponent(imageSet.folder, isDirectory: true)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try writePNG(imageSet.image, to: folder.appendingPathComponent(imageSet.filename))
      print("\(assetCatalogPath)/\(imageSet.folder)/\(imageSet.filename)")
      try writeImageSetContents(
        to: folder.appendingPathComponent("Contents.json"), filename: imageSet.filename,
        scale: imageSet.scale, template: imageSet.template)
      print("\(assetCatalogPath)/\(imageSet.folder)/Contents.json")
    }

    for (name, color) in [("icon.svg", brandColorHex), ("icon-dark.svg", "#FFFFFF")] {
      try pluginIconSVG(color: color).write(
        to: pluginAssets.appendingPathComponent(name), atomically: true, encoding: .utf8)
      print("\(pluginAssetsPath)/\(name)")
    }

    try FileManager.default.createDirectory(
      at: diskImageBackground.deletingLastPathComponent(), withIntermediateDirectories: true)
    try writePNG(renderDiskImageBackground(), to: diskImageBackground)
    print(diskImageBackgroundPath)
  } catch {
    print("write failed: \(error)")
    return 1
  }
  return 0
}

exit(main(arguments: CommandLine.arguments))
