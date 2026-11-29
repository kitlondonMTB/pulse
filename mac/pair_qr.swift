// Prints a QR code for a pairing link in the Terminal, and saves it as a PNG.
// Usage: swift pair_qr.swift "pulsemonitor://pair?..." [output.png]
import CoreImage
import AppKit

let args = CommandLine.arguments
guard args.count > 1 else { print("usage: pair_qr.swift <link> [out.png]"); exit(1) }
let link = args[1]

let filter = CIFilter(name: "CIQRCodeGenerator")!
filter.setValue(Data(link.utf8), forKey: "inputMessage")
filter.setValue("M", forKey: "inputCorrectionLevel")
let image = filter.outputImage!
let rep = NSCIImageRep(ciImage: image)
let w = Int(image.extent.width), h = Int(image.extent.height)

// Read modules into a grid
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                              samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSGraphicsContext.current?.imageInterpolation = .none
rep.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
NSGraphicsContext.restoreGraphicsState()

func dark(_ x: Int, _ y: Int) -> Bool {
    guard x >= 0, y >= 0, x < w, y < h else { return false }
    return (bitmap.colorAt(x: x, y: y)?.brightnessComponent ?? 1) < 0.5
}

// Two rows per line using half blocks, light-on-dark so phones read it in any Terminal theme.
let quiet = 2
var out = ""
var y = -quiet
while y < h + quiet {
    var line = "  \u{1B}[47m\u{1B}[30m"
    for x in -quiet..<(w + quiet) {
        let top = dark(x, y), bottom = dark(x, y + 1)
        line += top && bottom ? "█" : top ? "▀" : bottom ? "▄" : " "
    }
    out += line + "\u{1B}[0m\n"
    y += 2
}
print(out)

if args.count > 2 {
    let scaled = image.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
    let png = NSBitmapImageRep(ciImage: scaled).representation(using: .png, properties: [:])
    try? png?.write(to: URL(fileURLWithPath: args[2]))
}
