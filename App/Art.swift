// Small pictures drawn in code: the face, the keyboard, the sky and so on.
import AppKit
import SceneKit

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}

enum Art {
    /// Draws into a bitmap. The origin is bottom left.
    static func image(_ w: Int, _ h: Int, _ draw: (CGContext, CGFloat, CGFloat) -> Void) -> CGImage {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        draw(c, CGFloat(w), CGFloat(h))
        NSGraphicsContext.restoreGraphicsState()
        return c.makeImage()!
    }

    static func gradient(_ stops: [NSColor], _ w: Int = 8, _ h: Int = 512) -> CGImage {
        image(w, h) { _, w, h in
            NSGradient(colors: stops)!.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 90)
        }
    }

    enum Face { case open, blink, asleep }

    static func face(_ f: Face) -> CGImage {
        image(1040, 720) { c, w, h in
            // Black bezel, then the lit screen.
            rgb(0x2B2A33).setFill()
            NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: w, height: h), xRadius: 84, yRadius: 84).fill()
            let screen = NSBezierPath(roundedRect: NSRect(x: 34, y: 34, width: w - 68, height: h - 68),
                                      xRadius: 58, yRadius: 58)
            let colors = f == .asleep ? [rgb(0x5B6BA8), rgb(0x7E8CC6)] : [rgb(0xFFF1D2), rgb(0xFFFBEF)]
            NSGradient(colors: colors)!.draw(in: screen, angle: 90)

            let ink = f == .asleep ? rgb(0x262B52) : rgb(0x3A2A2A)
            let cx = w / 2, eyeY: CGFloat = 392, gap: CGFloat = 218

            rgb(0xFF8FA0, f == .asleep ? 0.75 : 0.85).setFill()
            for s in [-1, 1] as [CGFloat] {
                NSBezierPath(ovalIn: NSRect(x: cx + s * 335 - 72, y: 232, width: 144, height: 88)).fill()
            }
            ink.setStroke()
            for s in [-1, 1] as [CGFloat] {
                let x = cx + s * gap
                if f == .open {
                    ink.setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - 62, y: eyeY - 92, width: 124, height: 184)).fill()
                    rgb(0xFFFFFF).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - 34, y: eyeY + 18, width: 56, height: 60)).fill()
                    NSBezierPath(ovalIn: NSRect(x: x + 12, y: eyeY - 52, width: 28, height: 30)).fill()
                } else {
                    let p = NSBezierPath()
                    let up: CGFloat = f == .blink ? 62 : -62
                    p.move(to: NSPoint(x: x - 76, y: eyeY - up * 0.4))
                    p.curve(to: NSPoint(x: x + 76, y: eyeY - up * 0.4),
                            controlPoint1: NSPoint(x: x - 42, y: eyeY + up),
                            controlPoint2: NSPoint(x: x + 42, y: eyeY + up))
                    p.lineWidth = 26; p.lineCapStyle = .round; p.stroke()
                }
            }
            if f == .asleep {
                ink.setFill()
                NSBezierPath(ovalIn: NSRect(x: cx - 30, y: 214, width: 60, height: 50)).fill()
            } else {
                // Open, happy mouth.
                let m = NSBezierPath()
                m.move(to: NSPoint(x: cx - 78, y: 300))
                m.curve(to: NSPoint(x: cx + 78, y: 300), controlPoint1: NSPoint(x: cx - 30, y: 284),
                        controlPoint2: NSPoint(x: cx + 30, y: 284))
                m.curve(to: NSPoint(x: cx - 78, y: 300), controlPoint1: NSPoint(x: cx + 66, y: 150),
                        controlPoint2: NSPoint(x: cx - 66, y: 150))
                rgb(0x8E2F3A).setFill(); m.fill()
                c.saveGState(); m.addClip()
                rgb(0xFF7F86).setFill()
                NSBezierPath(ovalIn: NSRect(x: cx - 52, y: 158, width: 104, height: 76)).fill()
                c.restoreGState()
                m.lineWidth = 16; m.lineJoinStyle = .round; m.stroke()
            }
        }
    }

    static let keyboard = image(850, 525) { _, w, h in
        rgb(0xD9DCE6).setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: w, height: h)).fill()
        rgb(0x4A4A58).setFill()
        let cols = 9, rows = 3, x0: CGFloat = 70, kw = (w - 140) / CGFloat(cols)
        for r in 0..<rows { for c in 0..<cols {
            NSBezierPath(roundedRect: NSRect(x: x0 + CGFloat(c) * kw + 6, y: 262 + CGFloat(r) * 74, width: kw - 12,
                                             height: 62), xRadius: 16, yRadius: 16).fill()
        } }
        rgb(0xC3C7D4).setFill()
        NSBezierPath(roundedRect: NSRect(x: w / 2 - 150, y: 48, width: 300, height: 170), xRadius: 26, yRadius: 26).fill()
    }

    static let grass = image(512, 512) { _, w, h in
        rgb(0x86CF6B).setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: w, height: h)).fill()
        for i in 0..<4 { for j in 0..<4 {
            (i + j) % 2 == 0 ? rgb(0x79C45F).setFill() : rgb(0x93D978).setFill()
            let x = CGFloat(i) * 128 + (j % 2 == 0 ? 20 : 66), y = CGFloat(j) * 128 + 34
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: 46, height: 46), xRadius: 16, yRadius: 16).fill()
        } }
    }

    static let wall = image(512, 512) { _, w, h in
        rgb(0x5C6FA8).setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: w, height: h)).fill()
        rgb(0x6679B3).setFill()
        for i in 0..<4 { NSBezierPath(rect: NSRect(x: CGFloat(i) * 128, y: 0, width: 64, height: h)).fill() }
    }

    static let floor = image(512, 512) { _, w, h in
        for i in 0..<4 {
            [rgb(0xB97F56), rgb(0xC48A5F), rgb(0xB57A51), rgb(0xBF855B)][i].setFill()
            NSBezierPath(rect: NSRect(x: 0, y: CGFloat(i) * 128, width: w, height: 128)).fill()
            rgb(0x8F5C3D).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: CGFloat(i) * 128, width: w, height: 6)).fill()
            NSBezierPath(rect: NSRect(x: CGFloat((i * 210 + 90) % 512), y: CGFloat(i) * 128, width: 6, height: 128)).fill()
        }
    }

    /// Night sky for the round window.
    static let night = image(512, 512) { _, w, h in
        NSGradient(colors: [rgb(0x3D4F96), rgb(0x1C2557)])!.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 90)
        rgb(0xFFF3C4).setFill()
        NSBezierPath(ovalIn: NSRect(x: 232, y: 226, width: 150, height: 150)).fill()
        rgb(0xF3DFA0).setFill()
        NSBezierPath(ovalIn: NSRect(x: 268, y: 296, width: 34, height: 34)).fill()
        NSBezierPath(ovalIn: NSRect(x: 318, y: 262, width: 24, height: 24)).fill()
        rgb(0xFFFFFF, 0.9).setFill()
        for (x, y, r) in [(120, 350, 9), (180, 420, 6), (150, 240, 7), (400, 420, 8), (90, 180, 6), (420, 180, 7)] as [(CGFloat, CGFloat, CGFloat)] {
            NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
        }
        rgb(0x2B3A78).setFill()
        NSBezierPath(ovalIn: NSRect(x: -60, y: -150, width: 420, height: 270)).fill()
        NSBezierPath(ovalIn: NSRect(x: 230, y: -170, width: 420, height: 270)).fill()
    }

    static let z = image(256, 256) { _, _, _ in
        let base = NSFont.systemFont(ofSize: 210, weight: .black)
        let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded)!, size: 210)!
        let s = NSAttributedString(string: "z", attributes: [.font: font, .foregroundColor: rgb(0xFFFFFF)])
        s.draw(at: NSPoint(x: (256 - s.size().width) / 2, y: 20))
    }

    /// Soft round glow. Each stop is (distance from the centre, opacity).
    static func glow(_ hex: UInt32, _ stops: [(CGFloat, CGFloat)]) -> CGImage {
        image(256, 256) { c, w, _ in
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                               colors: stops.map { rgb(hex, $0.1).cgColor } as CFArray, locations: stops.map { $0.0 })!
            let m = CGPoint(x: w / 2, y: w / 2)
            c.drawRadialGradient(g, startCenter: m, startRadius: 0, endCenter: m, endRadius: w / 2, options: [])
        }
    }
    static let puff = glow(0xFFFFFF, [(0, 0.95), (0.5, 0.8), (1, 0)])
    static let halo = glow(0xFFD98A, [(0, 0.5), (0.35, 0.26), (0.7, 0.07), (1, 0)])
}
