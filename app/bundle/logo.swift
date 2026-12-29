// Draws the open book and the word Slovo, and writes icon.svg, mark.svg, wordmark.svg and
// lockup.svg next to this file. Run `swift logo.swift`, then `./icons.sh`.
// The gaps between the shapes are cut out of the paths, so the drawing works in any one color.
import CoreGraphics
import Foundation

let ink = "#f2f2ef", tile = "#0e0e10"

// MARK: The book, in its own units: u runs across the spread, v along the spine, z up.

let width = 12.0, depth = 8.0, spine = width / 2
let edge = 1.9, gutter = 1.0, crest = 4.0  // heights of the pages
let margin = 1.4, coverDrop = 0.7  // how far the cover reaches past the pages, and below them
let gap = 24.0, span = 690.0  // in icon units, of 1024
let scale = span / ((width + depth + 4 * margin) * cos(Double.pi / 6))

/// The isometric view.
func at(_ u: Double, _ v: Double, _ z: Double) -> CGPoint {
    CGPoint(x: (u + v) * cos(Double.pi / 6) * scale, y: ((u - v) / 2 - z) * scale)
}

func shape(_ draw: (CGMutablePath) -> Void) -> CGPath {
    let path = CGMutablePath()
    draw(path)
    path.closeSubpath()
    return path
}

typealias Profile = [(u: Double, z: Double)]
let left: Profile = [(0, edge), (2, edge + 0.5), (spine - 0.9, crest), (spine, gutter)]
let right: Profile = [(spine, gutter), (spine + 0.9, crest), (width - 2, edge + 0.5), (width, edge)]

func leaf(_ p: Profile) -> CGPath {
    let front = p.map { at($0.u, 0, $0.z) }, back = p.map { at($0.u, depth, $0.z) }
    return shape {
        $0.move(to: front[0])
        $0.addCurve(to: front[3], control1: front[1], control2: front[2])
        $0.addLine(to: back[3])
        $0.addCurve(to: back[0], control1: back[2], control2: back[1])
    }
}

func pageEnds(_ p: Profile) -> CGPath {
    let front = p.map { at($0.u, 0, $0.z) }
    return shape {
        $0.move(to: front[0])
        $0.addCurve(to: front[3], control1: front[1], control2: front[2])
        $0.addLine(to: at(p[3].u, 0, 0))
        $0.addLine(to: at(p[0].u, 0, 0))
    }
}

let pages = [
    leaf(left), leaf(right), pageEnds(left), pageEnds(right),
    shape { $0.addLines(between: [at(width, 0, edge), at(width, depth, edge), at(width, depth, 0), at(width, 0, 0)]) },
]
let cover = shape {
    $0.addLines(between: [
        at(-margin, -margin, -coverDrop), at(width + margin, -margin, -coverDrop),
        at(width + margin, depth + margin, -coverDrop), at(-margin, depth + margin, -coverDrop),
    ])
}

func outline(_ path: CGPath, _ width: Double) -> CGPath {
    path.copy(strokingWithWidth: width, lineCap: .butt, lineJoin: .round, miterLimit: 10).normalized()
}

func drawBook() -> CGPath {
    let book = CGMutablePath()
    // A shape loses half a gap on every side; the cover loses a whole one around the pages.
    var under = cover
    for page in pages { under = under.subtracting(page).subtracting(outline(page, gap * 2)) }
    book.addPath(under)
    for page in pages {
        var cut = page
        for other in pages { cut = cut.subtracting(outline(other, gap)) }
        book.addPath(cut)
    }
    return book
}

// MARK: The word, 700 units tall, all in one weight.

func drawWord() -> CGPath {
    let weight = 112.0
    let word = CGMutablePath()
    let s = CGMutablePath()
    s.move(to: CGPoint(x: 418, y: 178))
    s.addCurve(to: CGPoint(x: 238, y: 48), control1: CGPoint(x: 392, y: 96), control2: CGPoint(x: 324, y: 48))
    s.addCurve(to: CGPoint(x: 64, y: 192), control1: CGPoint(x: 136, y: 48), control2: CGPoint(x: 64, y: 106))
    s.addCurve(to: CGPoint(x: 246, y: 344), control1: CGPoint(x: 64, y: 290), control2: CGPoint(x: 150, y: 320))
    s.addCurve(to: CGPoint(x: 432, y: 504), control1: CGPoint(x: 346, y: 369), control2: CGPoint(x: 432, y: 402))
    s.addCurve(to: CGPoint(x: 242, y: 652), control1: CGPoint(x: 432, y: 592), control2: CGPoint(x: 352, y: 652))
    s.addCurve(to: CGPoint(x: 46, y: 508), control1: CGPoint(x: 144, y: 652), control2: CGPoint(x: 72, y: 598))
    word.addPath(outline(s, weight))
    word.addRect(CGRect(x: 562, y: -30, width: weight, height: 730))
    for x in [742.0, 1700.0] {
        let o = CGPath(ellipseIn: CGRect(x: x + weight / 2, y: 188 + weight / 2, width: 524 - weight, height: 524 - weight), transform: nil)
        word.addPath(outline(o, weight))
    }
    word.addPath(shape {
        $0.addLines(between: [(1252, 200), (1374, 200), (1483, 560), (1592, 200), (1714, 200), (1543, 700), (1423, 700)]
            .map { CGPoint(x: $0.0, y: $0.1) })
    })
    return word
}

// MARK: Writing

func placed(_ path: CGPath, _ x: Double, _ y: Double, _ k: Double) -> CGPath {
    // Puts the path's top left corner at x, y.
    let box = path.boundingBoxOfPath
    var t = CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: x - box.minX * k, ty: y - box.minY * k)
    return path.copy(using: &t)!
}

func data(_ path: CGPath) -> String {
    var out = ""
    func n(_ p: CGPoint) -> String {
        [p.x, p.y].map { v in
            let r = (Double(v) * 10).rounded() / 10
            return r == r.rounded() ? String(Int(r)) : String(r)
        }.joined(separator: " ")
    }
    path.applyWithBlock {
        let p = $0.pointee.points
        switch $0.pointee.type {
        case .moveToPoint: out += "M" + n(p[0])
        case .addLineToPoint: out += "L" + n(p[0])
        case .addQuadCurveToPoint: out += "Q" + n(p[0]) + " " + n(p[1])
        case .addCurveToPoint: out += "C" + n(p[0]) + " " + n(p[1]) + " " + n(p[2])
        case .closeSubpath: out += "Z"
        @unknown default: break
        }
    }
    return out
}

let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
func write(_ name: String, _ width: Double, _ height: Double, _ body: String) throws {
    let w = Int(width.rounded(.up)), h = Int(height.rounded(.up))
    try """
    <svg xmlns="http://www.w3.org/2000/svg" width="\(w)" height="\(h)" viewBox="0 0 \(w) \(h)">
    \(body)
    </svg>

    """.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
}

let book = drawBook(), word = drawWord()
let bookBox = book.boundingBoxOfPath, wordBox = word.boundingBoxOfPath

try write("icon.svg", 1024, 1024, """
      <!-- Made by logo.swift. icons.sh shows the "small" book instead of the "full" one up to 24 px,
           where the full one only blurs. -->
      <rect x="100" y="100" width="824" height="824" rx="185" fill="\(tile)"/>
      <path class="full" fill="\(ink)" d="\(data(placed(book, 512 - bookBox.width / 2, 512 - bookBox.height / 2, 1)))"/>
      <path class="small" display="none" fill="\(ink)" d="M192 320Q384 288 464 384V768Q384 672 192 704ZM832 320Q640 288 560 384V768Q640 672 832 704Z"/>
    """)
func one(_ paths: CGPath...) -> String { "  <path fill=\"currentColor\" d=\"\(paths.map(data).joined())\"/>" }
try write("mark.svg", bookBox.width, bookBox.height, one(placed(book, 0, 0, 1)))
try write("wordmark.svg", wordBox.width, wordBox.height, one(placed(word, 0, 0, 1)))
let k = 0.42, height = bookBox.height, space = 70.0
try write("lockup.svg", bookBox.width + space + wordBox.width * k, height,
          one(placed(book, 0, 0, 1), placed(word, bookBox.width + space, (height - wordBox.height * k) / 2, k)))
