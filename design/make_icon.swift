// Draws Pulse's 1024×1024 app icon: a hand-drawn brush pulse line, cream on warm clay.
// Usage: swift make_icon.swift out.png
import AppKit

let size: CGFloat = 1024
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: cs, components: [r / 255, g / 255, b / 255, a])!
}

// Seeded random so the icon is the same every time
var seed: UInt64 = 0x5EED_CAFE
func rand() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat((seed >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
}
/// Smooth wobble: a few sines with random phases
struct Wobble {
    let phases = (0..<3).map { _ in rand() * .pi * 2 }
    var freqs: [CGFloat] = [1.3, 3.1, 7.7]
    let amps: [CGFloat]
    init(amps: [CGFloat], freqs: [CGFloat] = [1.3, 3.1, 7.7]) { self.amps = amps; self.freqs = freqs }
    func at(_ t: CGFloat) -> CGFloat {
        var v: CGFloat = 0
        for i in 0..<3 { v += amps[i] * sin(freqs[i] * t * .pi * 2 + phases[i]) }
        return v
    }
}

// Background: flat warm clay
ctx.setFillColor(rgb(217, 119, 87))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

// The pulse line (y up). Slightly uneven, like it was drawn by hand.
let mid: CGFloat = 500
let corners: [CGPoint] = [
    .init(x: 150, y: mid + 4), .init(x: 350, y: mid - 4), .init(x: 414, y: mid - 60),
    .init(x: 502, y: mid + 240), .init(x: 596, y: mid - 222), .init(x: 664, y: mid + 6),
    .init(x: 784, y: mid - 2),
]

// Smooth the corners a little (Catmull-Rom), then densely sample
func catmull(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ t: CGFloat) -> CGPoint {
    let t2 = t * t, t3 = t2 * t
    func c(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
        0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
    }
    return CGPoint(x: c(p0.x, p1.x, p2.x, p3.x), y: c(p0.y, p1.y, p2.y, p3.y))
}
var smooth: [CGPoint] = []
for i in 0..<(corners.count - 1) {
    let p0 = corners[max(0, i - 1)], p1 = corners[i], p2 = corners[i + 1], p3 = corners[min(corners.count - 1, i + 2)]
    for k in 0..<40 {
        // mostly straight, rounding only near the corners
        let t = CGFloat(k) / 40
        let straight = CGPoint(x: p1.x + (p2.x - p1.x) * t, y: p1.y + (p2.y - p1.y) * t)
        let curved = catmull(p0, p1, p2, p3, t)
        let edge = min(t, 1 - t) * 2 // 0 at corners, 1 in the middle
        let mixAmt = max(0, 1 - edge * 3)
        smooth.append(CGPoint(x: straight.x + (curved.x - straight.x) * mixAmt, y: straight.y + (curved.y - straight.y) * mixAmt))
    }
}
smooth.append(corners.last!)
let pathPts = smooth

var samples: [(p: CGPoint, t: CGFloat)] = []
var lengths: [CGFloat] = []
for i in 0..<(pathPts.count - 1) {
    lengths.append(hypot(pathPts[i + 1].x - pathPts[i].x, pathPts[i + 1].y - pathPts[i].y))
}
let total = lengths.reduce(0, +)
var run: CGFloat = 0
for i in 0..<(pathPts.count - 1) {
    let a = pathPts[i], b = pathPts[i + 1], l = lengths[i]
    let steps = max(1, Int(l / 1.5))
    for s in 0...steps {
        let f = CGFloat(s) / CGFloat(steps)
        samples.append((CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f), (run + l * f) / total))
    }
    run += l
}

// Gentle hand drift for the whole line
let wobX = Wobble(amps: [4, 2, 0.8])
let wobY = Wobble(amps: [5, 2.5, 1])
// Soft lumps in the thickness, at the same scale as the dot's lumps
let lumpW = Wobble(amps: [2.6, 1.5, 0.6], freqs: [3, 6, 10])
// Each side bulges a little on its own, so the edges aren't mirror images
let lumpN = Wobble(amps: [1.8, 1.0, 0.4], freqs: [2, 5, 9])

// One solid shape: overlapping round stamps in a single colour give a crisp outline
ctx.setFillColor(rgb(250, 246, 238))
for (i, s) in samples.enumerated() {
    let t = s.t
    let taper = min(1, 0.72 + t * 6)                 // starts a touch thinner, like a pen landing
    let w = (48 + lumpW.at(t)) * taper
    let a = samples[max(0, i - 3)].p, b = samples[min(samples.count - 1, i + 3)].p
    let len = max(0.001, hypot(b.x - a.x, b.y - a.y))
    let nx = -(b.y - a.y) / len, ny = (b.x - a.x) / len
    let x = s.p.x + wobX.at(t) + nx * lumpN.at(t)
    let y = s.p.y + wobY.at(t) + ny * lumpN.at(t)
    ctx.fillEllipse(in: CGRect(x: x - w / 2, y: y - w / 2, width: w, height: w))
}

// Hand-drawn dot at the end: a slightly lumpy blob
let dotC = CGPoint(x: 874, y: mid + 2)
let blob = CGMutablePath()
let ph: [CGFloat] = [1.9, 0.4, 3.0] // fixed so the ball keeps its shape
for i in 0...180 {
    let a = CGFloat(i) / 180 * .pi * 2
    let r = 58 + 4 * sin(2 * a + ph[0]) + 2.5 * sin(3 * a + ph[1]) + 1.2 * sin(5 * a + ph[2])
    let pt = CGPoint(x: dotC.x + cos(a) * r, y: dotC.y + sin(a) * r)
    if i == 0 { blob.move(to: pt) } else { blob.addLine(to: pt) }
}
blob.closeSubpath()
ctx.addPath(blob)
ctx.setFillColor(rgb(250, 246, 238))
ctx.fillPath()

let img = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! img.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
