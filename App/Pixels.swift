// The creature, drawn pixel by pixel. One character is one pixel, "." is clear.
import AppKit

func rgb(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

enum Pixels {
    static let width = 22, height = 18

    private static let colors: [Character: NSColor] = [
        "K": rgb(0x2B2A33), "S": rgb(0xD5D8E2), "D": rgb(0x8E93A6),   // bezel, silver, silver in shade
        "B": rgb(0xFFF4D6), "E": rgb(0x3A2A2A), "P": rgb(0xFF8FA0),   // lit screen, eyes, cheeks
        "N": rgb(0x4A5794), "Z": rgb(0xC3CCF5), "Q": rgb(0x9A78A8),   // sleeping screen, eyes, cheeks
        "R": rgb(0xE8433F), "W": rgb(0xFFFFFF), "O": rgb(0xF0803C), "L": rgb(0x8A5236),   // shoes, cup
    ]

    private static func laptop(_ face: [String]) -> [String] {
        [".SSSSSSSSSSSSSSS.", "SKKKKKKKKKKKKKKKS"] + face.map { "SK\($0)KS" }
            + ["SKKKKKKKKKKKKKKKS", "SSSSSSSSSSSSSSSSS", "DDDDDDDDDDDDDDDDD"]
    }
    private static let open = laptop([
        "BBBBBBBBBBBBB",
        "BBEEBBBBBEEBB",
        "BBEEBBBBBEEBB",
        "BBEEBBBBBEEBB",
        "BPPBEBBBEBPPB",
        "BBBBBEEEBBBBB",
        "BBBBBBBBBBBBB"])
    private static let blink = laptop([
        "BBBBBBBBBBBBB",
        "BBBBBBBBBBBBB",
        "BBBBBBBBBBBBB",
        "BBEEBBBBBEEBB",
        "BPPBEBBBEBPPB",
        "BBBBBEEEBBBBB",
        "BBBBBBBBBBBBB"])
    private static let shut = laptop([
        "NNNNNNNNNNNNN",
        "NNNNNNNNNNNNN",
        "NNZNZNNNZNZNN",
        "NNNZNNNNNZNNN",
        "NQQNNNNNNNQQN",
        "NNNNNNZNNNNNN",
        "NNNNNNNNNNNNN"])
    private static let cup = ["LLLL", "WWWW", "OOOO", "OOOO", "WWWW"]

    /// Stacks parts at (x, y) from the top left. Clear pixels let the part below show.
    private static func image(_ parts: [([String], Int, Int)]) -> NSImage {
        var grid = [[Character]](repeating: [Character](repeating: ".", count: width), count: height)
        for (rows, x, y) in parts {
            for (j, row) in rows.enumerated() {
                for (i, c) in row.enumerated() where c != "." && grid.indices.contains(y + j) && grid[0].indices.contains(x + i) {
                    grid[y + j][x + i] = c
                }
            }
        }
        // One pixel is one point, so the edges stay sharp on every screen.
        return NSImage(size: NSSize(width: width, height: height), flipped: true) { _ in
            NSGraphicsContext.current?.shouldAntialias = false
            for (y, row) in grid.enumerated() {
                for (x, c) in row.enumerated() {
                    guard let color = colors[c] else { continue }
                    color.setFill()
                    NSRect(x: x, y: y, width: 1, height: 1).fill()
                }
            }
            return true
        }
    }

    private static func runner(_ face: [String], _ step: Int) -> NSImage {
        let down = ["DD.", "DD.", "RRR"], up = ["DD.", "RRR"]
        let bob = step % 2                       // up in the air between two steps
        let left = step == 0 ? down : up, right = step == 2 ? down : up
        return image([(left, 4, 15 - bob), (right, 10, 15 - bob), (face, 0, 3 - bob),
                      (["SS"], 16, 10 - bob), (cup, 18, 7 - bob)])
    }

    /// Four steps of a run with a coffee, repeated, with one blink.
    static let awake: [NSImage] = (0..<24).map { runner($0 == 20 || $0 == 21 ? blink : open, $0 % 4) }
    /// Sits and breathes.
    static let asleep: [NSImage] = [shut, shut.enumerated().filter { $0.offset != 2 }.map(\.element)].map { body in
        image([(["DDRR"], 2, 17), (["DDRR"], 11, 17), (body, 0, 17 - body.count)])
    }
}
