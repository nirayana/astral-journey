import AstralEngine
import UIKit

/// The saved reading as a designed document, in the app's own look (FB-03).
///
/// The reader is the hero, and the pages follow the reading's four parts: who you are (the night
/// you were born, then your signatures), your life area by area (a page for each topic, one big
/// idea first), what you're made of (each planet's force, the planets, the yogas), and when (the
/// current chapter). Learning material sits
/// at the back, where it waits until it's wanted. One idea per page; the same small chart on every
/// topic page, lit where that topic lives; sources and notes always visible, never shouting.
///
/// A4, real selectable text, natural page breaks. The file details carry only a title and the
/// app's name.
nonisolated enum ReadingPDFRenderer {
    // The app's palette: night for the cover and signatures, paper and ink for the rest.
    static let night = UIColor(red: 0.071, green: 0.102, blue: 0.082, alpha: 1)
    static let nightCard = UIColor(red: 0.094, green: 0.125, blue: 0.106, alpha: 1)
    static let cream = UIColor(red: 0.91, green: 0.93, blue: 0.894, alpha: 1)
    static let coverMuted = UIColor(red: 0.64, green: 0.675, blue: 0.616, alpha: 1)
    static let matchaLight = UIColor(red: 0.616, green: 0.722, blue: 0.573, alpha: 1)
    static let goldLight = UIColor(red: 0.89, green: 0.78, blue: 0.48, alpha: 1)
    static let ink = UIColor(red: 0.106, green: 0.133, blue: 0.114, alpha: 1)
    static let muted = UIColor(red: 0.345, green: 0.365, blue: 0.325, alpha: 1)
    static let faint = UIColor(red: 0.41, green: 0.43, blue: 0.39, alpha: 1)
    static let matcha = UIColor(red: 0.31, green: 0.43, blue: 0.28, alpha: 1)
    static let gold = UIColor(red: 0.49, green: 0.37, blue: 0.05, alpha: 1)
    static let amber = UIColor(red: 0.55, green: 0.38, blue: 0.05, alpha: 1)
    static let paperCard = UIColor(red: 0.955, green: 0.96, blue: 0.94, alpha: 1)
    static let track = UIColor(red: 0.89, green: 0.905, blue: 0.87, alpha: 1)

    static func hex(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
    /// The planets' ink colours, light pages and night pages (Theme.planetInk).
    static let planetLight: [String: UInt32] = ["Sun": 0xA9551A, "Moon": 0x326FA8, "Mars": 0xBF4035, "Mercury": 0x127861,
                                                "Jupiter": 0x89660B, "Venus": 0xBF3577, "Saturn": 0x3F4FA0, "Rahu": 0x7B5BB5, "Ketu": 0xA0522D]
    static let planetDark: [String: UInt32] = ["Sun": 0xDE7328, "Moon": 0x5794CD, "Mars": 0xD6736B, "Mercury": 0x18A382,
                                               "Jupiter": 0xB8890F, "Venus": 0xD66D9F, "Saturn": 0x808CCD, "Rahu": 0x9D85C8, "Ketu": 0xCF7A53]
    static let short = ["Su": "Sun", "Mo": "Moon", "Ma": "Mars", "Me": "Mercury", "Ju": "Jupiter", "Ve": "Venus",
                        "Sa": "Saturn", "Ra": "Rahu", "Ke": "Ketu"]
    static func planet(in title: String) -> String? { planetLight.keys.first { title.contains($0) } }

    static func serif(_ size: CGFloat, _ weight: UIFont.Weight = .regular, italic: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        var d = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        if italic, let i = d.withSymbolicTraits(d.symbolicTraits.union(.traitItalic)) { d = i }
        return UIFont(descriptor: d, size: size)
    }
    static func sans(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont { .systemFont(ofSize: size, weight: weight) }
    static func text(_ s: String, _ font: UIFont, _ color: UIColor, align: NSTextAlignment = .left,
                     indent: CGFloat = 0, tracking: CGFloat = 0, leading: CGFloat = 0.3) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = font.pointSize * leading
        p.alignment = align
        p.headIndent = indent
        p.firstLineHeadIndent = indent
        return NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p, .kern: tracking])
    }
    static func eyebrow(_ s: String, _ color: UIColor) -> NSAttributedString {
        text(s.uppercased(), sans(7.5, .semibold), color, tracking: 1.8)
    }
    static func height(_ s: NSAttributedString, _ width: CGFloat) -> CGFloat {
        ceil(s.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
    }
    @discardableResult
    static func put(_ s: NSAttributedString, x: CGFloat, y: CGFloat, width: CGFloat) -> CGFloat {
        let h = height(s, width)
        s.draw(with: CGRect(x: x, y: y, width: width, height: h), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return y + h
    }

    static func data(_ doc: ReadingDocument) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: ReadingDocument.title,
                               kCGPDFContextCreator as String: "Astral Journey"]
        return UIGraphicsPDFRenderer(bounds: page, format: format).pdfData { ctx in
            let cg = ctx.cgContext
            let topics = doc.reading.topics.filter { !$0.statements.isEmpty || $0.omitted != nil }
            ctx.beginPage(); cover(doc, page: page, cg: cg)
            var pages = Pages(ctx: ctx, page: page, number: 1, name: doc.name)
            pages.glance(doc, glance: topics.first { $0.id == "glance" })
            let parts = topics.filter { $0.id != "glance" }
            for (i, topic) in parts.enumerated() {
                pages.topic(topic, number: i + 1, of: parts.count, doc: doc)
            }
            pages.learn(doc)
            pages.footer()
        }
    }

    // MARK: Night pages

    /// A deterministic scatter of faint stars, different for every chart.
    static func stars(_ seed: UInt64, in rect: CGRect, count: Int, cg: CGContext, avoid: [CGRect] = []) {
        var s = seed
        func next() -> CGFloat { s = s &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(s >> 33) / CGFloat(1 << 31) }
        for _ in 0..<count {
            let p = CGPoint(x: rect.minX + next() * rect.width, y: rect.minY + next() * rect.height)
            let r = 0.35 + next() * 0.9, a = 0.18 + next() * 0.5
            if avoid.contains(where: { $0.insetBy(dx: -6, dy: -6).contains(p) }) { continue }
            cg.setFillColor(cream.withAlphaComponent(a).cgColor)
            cg.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        }
    }

    /// The Moon as it was at birth: lit from the right while waxing, from the left while waning.
    static func moon(_ m: ReadingDocument.Extras.Moon, centre c: CGPoint, radius r: CGFloat, cg: CGContext) {
        for i in stride(from: 5, through: 1, by: -1) {   // a soft glow
            let g = r + CGFloat(i) * r * 0.16
            cg.setFillColor(goldLight.withAlphaComponent(0.025 + 0.012 * CGFloat(m.illumination)).cgColor)
            cg.fillEllipse(in: CGRect(x: c.x - g, y: c.y - g, width: g * 2, height: g * 2))
        }
        cg.setFillColor(UIColor(red: 0.16, green: 0.19, blue: 0.17, alpha: 1).cgColor)
        cg.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        let k = max(0, min(1, m.illumination)), side: CGFloat = m.waxing ? 1 : -1
        let path = CGMutablePath()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        for i in 1...48 {   // the lit limb, top to bottom
            let t = CGFloat.pi * CGFloat(i) / 48
            path.addLine(to: CGPoint(x: c.x + side * r * sin(t), y: c.y - r * cos(t)))
        }
        let e = r * abs(1 - 2 * k), bulge: CGFloat = k < 0.5 ? side : -side
        for i in 1...48 {   // the terminator, bottom to top
            let t = CGFloat.pi * CGFloat(i) / 48
            path.addLine(to: CGPoint(x: c.x + bulge * e * sin(t), y: c.y + r * cos(t)))
        }
        path.closeSubpath()
        cg.addPath(path)
        cg.setFillColor(UIColor(red: 0.95, green: 0.92, blue: 0.82, alpha: 1).cgColor)
        cg.fillPath()
        cg.setStrokeColor(cream.withAlphaComponent(0.25).cgColor)
        cg.setLineWidth(0.6)
        cg.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    /// The North Indian chart, house 1 at the top. `lit` houses are tinted; `labels` writes signs and planets.
    static func chart(_ x: ReadingDocument.Extras, in box: CGRect, cg: CGContext, line: UIColor, lit: Set<Int>, litColour: UIColor,
                      labels: Bool, planetColours: [String: UInt32], labelColour: UIColor) {
        let s = box.width
        func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint { CGPoint(x: box.minX + s * u, y: box.minY + s * v) }
        let shapes: [[(CGFloat, CGFloat)]] = [
            [(0.5, 0), (0.75, 0.25), (0.5, 0.5), (0.25, 0.25)], [(0, 0), (0.5, 0), (0.25, 0.25)], [(0, 0), (0.25, 0.25), (0, 0.5)],
            [(0, 0.5), (0.25, 0.25), (0.5, 0.5), (0.25, 0.75)], [(0, 0.5), (0.25, 0.75), (0, 1)], [(0, 1), (0.25, 0.75), (0.5, 1)],
            [(0.5, 1), (0.25, 0.75), (0.5, 0.5), (0.75, 0.75)], [(0.5, 1), (0.75, 0.75), (1, 1)], [(1, 1), (0.75, 0.75), (1, 0.5)],
            [(1, 0.5), (0.75, 0.75), (0.5, 0.5), (0.75, 0.25)], [(1, 0.5), (0.75, 0.25), (1, 0)], [(1, 0), (0.75, 0.25), (0.5, 0)],
        ]
        for h in lit where (1...12).contains(h) {
            let pts = shapes[h - 1].map { p($0.0, $0.1) }
            cg.move(to: pts[0]); pts.dropFirst().forEach { cg.addLine(to: $0) }; cg.closePath()
            cg.setFillColor(litColour.cgColor); cg.fillPath()
        }
        cg.setStrokeColor(line.cgColor)
        cg.setLineWidth(max(0.5, s / 420))
        cg.stroke(box)
        cg.move(to: p(0, 0)); cg.addLine(to: p(1, 1)); cg.move(to: p(1, 0)); cg.addLine(to: p(0, 1))
        cg.move(to: p(0.5, 0)); cg.addLine(to: p(1, 0.5)); cg.addLine(to: p(0.5, 1)); cg.addLine(to: p(0, 0.5)); cg.closePath()
        cg.strokePath()
        guard labels else { return }
        let spots: [(CGFloat, CGFloat)] = [(0.5, 0.25), (0.25, 0.1), (0.1, 0.25), (0.25, 0.5), (0.1, 0.75), (0.25, 0.9),
                                           (0.5, 0.75), (0.75, 0.9), (0.9, 0.75), (0.75, 0.5), (0.9, 0.25), (0.75, 0.1)]
        let size = max(7, s / 30)
        for (i, spot) in spots.enumerated() where i < x.housePlanets.count {
            let c = p(spot.0, spot.1)
            text("\(x.houseSigns[i] + 1)", sans(size * 0.7), labelColour, align: .center)
                .draw(in: CGRect(x: c.x - 20, y: c.y - size * 1.6, width: 40, height: size))
            let row = NSMutableAttributedString()
            for (j, pl) in x.housePlanets[i].enumerated() {
                if j > 0 { row.append(text(" ", serif(size), labelColour)) }
                row.append(text(pl, serif(size, .semibold), hex(planetColours[short[pl] ?? ""] ?? 0xE8EDE4)))
            }
            let lp = NSMutableParagraphStyle(); lp.alignment = .center
            row.addAttribute(.paragraphStyle, value: lp, range: NSRange(location: 0, length: row.length))
            row.draw(with: CGRect(x: c.x - s * 0.14, y: c.y - size * 0.45, width: s * 0.28, height: size * 3), options: [.usesLineFragmentOrigin], context: nil)
        }
    }

    /// The one cover: the chart at the centre of its own sky, and beneath it the signatures, read
    /// left to right like the app's cards: the Moon at birth, the birth star, the name syllable.
    /// The wheel is drawn like Today's hora wheel: each sign in its ruler's colour, the rising sign
    /// in gold, every planet at its true degree, a gold needle from the Moon to its star.
    static func cover(_ doc: ReadingDocument, page: CGRect, cg: CGContext) {
        let x = doc.extras
        night.setFill(); cg.fill(page)
        let m: CGFloat = 50, w = page.width - m * 2
        let c = CGPoint(x: page.midX, y: 306)
        let outer: CGFloat = 158, inner: CGFloat = 131, track: CGFloat = 123
        let band = CGRect(x: m, y: 512, width: w, height: 160)
        stars(x.seed, in: page.insetBy(dx: 16, dy: 16), count: 210, cg: cg,
              avoid: [CGRect(x: c.x - outer - 30, y: c.y - outer - 30, width: (outer + 30) * 2, height: (outer + 30) * 2),
                      CGRect(x: m, y: 36, width: w, height: 100), band.insetBy(dx: -6, dy: -6), CGRect(x: m, y: 700, width: w, height: 120)])

        // The name, and the chart in one line.
        var y = put(eyebrow("Astral Journey  ·  " + ReadingDocument.title, coverMuted.withAlphaComponent(0.9)).centred, x: m, y: 46, width: w)
        if let name = doc.name { y = put(text(name, serif(28, .semibold), cream, align: .center), x: m, y: y + 8, width: w) }
        put(text(x.summary, sans(8.5), coverMuted, align: .center), x: m, y: y + 5, width: w)

        // The wheel. The rising sign sits at the top; signs run anticlockwise, as the houses do.
        let risingMid = Double(x.ascendantSign) * 30 + 15
        func angle(_ lon: Double) -> CGFloat { CGFloat((-90 - (lon - risingMid)) * .pi / 180) }
        func at(_ lon: Double, _ r: CGFloat) -> CGPoint { CGPoint(x: c.x + r * cos(angle(lon)), y: c.y + r * sin(angle(lon))) }
        for i in stride(from: 6, through: 1, by: -1) {
            let g = outer + CGFloat(i) * 7
            cg.setFillColor(matchaLight.withAlphaComponent(0.014).cgColor)
            cg.fillEllipse(in: CGRect(x: c.x - g, y: c.y - g, width: g * 2, height: g * 2))
        }
        let glyphs = ["♈︎", "♉︎", "♊︎", "♋︎", "♌︎", "♍︎", "♎︎", "♏︎", "♐︎", "♑︎", "♒︎", "♓︎"]
        for sign in 0..<12 {
            let start = Double(sign) * 30, end = start + 30
            let path = CGMutablePath()
            let a0 = angle(start + 0.6), a1 = angle(end - 0.6)
            path.addArc(center: c, radius: outer, startAngle: a0, endAngle: a1, clockwise: true)
            path.addArc(center: c, radius: inner, startAngle: a1, endAngle: a0, clockwise: false)
            path.closeSubpath()
            let lord = sign < x.signLords.count ? x.signLords[sign] : ""
            let rising = sign == x.ascendantSign
            cg.addPath(path)
            cg.setFillColor(hex(planetDark[lord] ?? 0x9DB892).withAlphaComponent(rising ? 0.55 : 0.26).cgColor)
            cg.fillPath()
            if rising { cg.addPath(path); cg.setStrokeColor(goldLight.cgColor); cg.setLineWidth(1.1); cg.strokePath() }
            let g = at(start + 15, (outer + inner) / 2)
            text(glyphs[sign], sans(10), cream.withAlphaComponent(rising ? 1 : 0.8), align: .center)
                .draw(in: CGRect(x: g.x - 10, y: g.y - 7, width: 20, height: 14))
        }
        cg.setStrokeColor(cream.withAlphaComponent(0.12).cgColor); cg.setLineWidth(0.6)
        cg.strokeEllipse(in: CGRect(x: c.x - track, y: c.y - track, width: track * 2, height: track * 2))
        var placed: [(Double, CGFloat)] = []
        for (p, lon) in x.longitudes.sorted(by: { $0.value < $1.value }) {
            var r = track
            while placed.contains(where: { abs($0.0 - lon) < 5 && abs($0.1 - r) < 1 }) { r -= 8 }
            placed.append((lon, r))
            let d = at(lon, r)
            cg.setFillColor(hex(planetDark[p] ?? 0xE8EDE4).cgColor)
            cg.fillEllipse(in: CGRect(x: d.x - 3, y: d.y - 3, width: 6, height: 6))
        }
        let asc = at(x.ascendantLongitude, outer + 8)
        text("As", sans(7, .semibold), goldLight, align: .center).draw(in: CGRect(x: asc.x - 10, y: asc.y - 5, width: 20, height: 10))
        if let moonLon = x.longitudes["Moon"] {
            let a = at(moonLon, track - 4), b = at(moonLon, outer + 10)
            cg.setStrokeColor(goldLight.cgColor); cg.setLineWidth(1.3)
            cg.move(to: a); cg.addLine(to: b); cg.strokePath()
            cg.setFillColor(goldLight.cgColor)
            cg.fillEllipse(in: CGRect(x: b.x - 3.2, y: b.y - 3.2, width: 6.4, height: 6.4))
            let l = at(moonLon, outer + 23)
            text(x.star.name, serif(8.5, .semibold, italic: true), goldLight, align: .center)
                .draw(in: CGRect(x: l.x - 34, y: l.y - 6, width: 68, height: 12))
        }
        let side: CGFloat = (track - 12) * sqrt(2)
        chart(x, in: CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side), cg: cg,
              line: matchaLight.withAlphaComponent(0.55), lit: [1], litColour: goldLight.withAlphaComponent(0.09),
              labels: true, planetColours: planetDark, labelColour: coverMuted)

        // The signatures band: three columns divided by hairlines, as one card.
        cg.setFillColor(nightCard.cgColor)
        cg.addPath(UIBezierPath(roundedRect: band, cornerRadius: 18).cgPath); cg.fillPath()
        let left: CGFloat = 132, right: CGFloat = 120, middle = band.width - left - right
        cg.setFillColor(goldLight.withAlphaComponent(0.18).cgColor)
        cg.fill(CGRect(x: band.minX + left, y: band.minY + 22, width: 0.6, height: band.height - 44))
        cg.fill(CGRect(x: band.maxX - right, y: band.minY + 22, width: 0.6, height: band.height - 44))
        // The Moon at birth.
        moon(x.moon, centre: CGPoint(x: band.minX + left / 2, y: band.minY + 56), radius: 26, cg: cg)
        var ly = put(eyebrow("Moon at birth", coverMuted).centred, x: band.minX + 8, y: band.minY + 96, width: left - 16)
        ly = put(text(x.moon.phase, serif(12.5, .semibold), cream, align: .center), x: band.minX + 8, y: ly + 3, width: left - 16)
        put(text("\(Int((x.moon.illumination * 100).rounded()))% lit · \(x.moon.waxing ? "waxing" : "waning")", sans(8), coverMuted, align: .center),
            x: band.minX + 8, y: ly + 1, width: left - 16)
        // The birth star.
        let mx = band.minX + left + 14, mw = middle - 28
        var my = put(eyebrow("Born under the star", goldLight.withAlphaComponent(0.9)).centred, x: mx, y: band.minY + 22, width: mw)
        my = put(text(x.star.name, serif(36, .semibold), cream, align: .center), x: mx, y: my + 2, width: mw)
        my = put(text(x.star.realSky.replacingOccurrences(of: "In the real sky: ", with: "").replacingOccurrences(of: ".", with: ""),
                      serif(10.5, italic: true), goldLight, align: .center), x: mx, y: my + 2, width: mw)
        put(text(x.star.line, sans(8), coverMuted, align: .center), x: mx, y: my + 8, width: mw)
        // The name syllable.
        let rx = band.maxX - right + 8, rw = right - 16
        var ry = put(eyebrow("Name syllable", coverMuted).centred, x: rx, y: band.minY + 22, width: rw)
        ry = put(text(x.star.syllable, serif(42, .semibold), goldLight, align: .center), x: rx, y: ry + 2, width: rw)
        put(text(x.star.syllables.joined(separator: " · "), sans(8), coverMuted, align: .center), x: rx, y: ry + 2, width: rw)

        // Western and Vedic, in one line.
        let shifts = x.shifts.map { "\($0.body == "Ascendant" ? "Rising" : $0.body) \($0.western) → \($0.vedic)" }.joined(separator: "     ")
        var fy = put(text(shifts, sans(8.5), cream.withAlphaComponent(0.85), align: .center), x: m, y: band.maxY + 16, width: w)
        fy = put(text("Western → Vedic: the two zodiacs now sit \(x.zodiacGap) apart, and this reading uses the Vedic one.",
                      sans(7.5), coverMuted, align: .center), x: m, y: fy + 3, width: w)

        // At the foot, quietly: the details chosen, the settings and the date, then the signature.
        var metas: [String] = []
        for b in doc.blocks { if case .meta(let mm) = b, mm != x.summary { metas.append(mm) } }
        // Laid out below the zodiac line, never over it.
        var ty = fy + 14
        for mm in metas { ty = put(text(mm, sans(7.5), coverMuted, align: .center), x: m, y: ty, width: w) + 1.5 }
        signature(page: page, cg: cg, dark: true, right: nil)
    }

    /// The footer signature on every page: a hairline, the mark, and where you are.
    static func signature(page: CGRect, cg: CGContext, dark: Bool, right: String?) {
        let m: CGFloat = 56, y = page.height - 40
        cg.setFillColor((dark ? goldLight : faint).withAlphaComponent(dark ? 0.3 : 0.35).cgColor)
        cg.fill(CGRect(x: m, y: y, width: page.width - m * 2, height: 0.5))
        let mark = NSMutableAttributedString(attributedString: text("✦  ", sans(8), dark ? goldLight : matcha))
        mark.append(eyebrow("Astral Journey", dark ? coverMuted : faint))
        if let right {
            put(mark, x: m, y: y + 8, width: 200)
            put(text(right, sans(7.5), faint, align: .right), x: page.width - m - 300, y: y + 8, width: 300)
        } else {
            put(mark.centred, x: m, y: y + 8, width: page.width - m * 2)
        }
    }

    // MARK: Light pages

    struct Pages {
        let ctx: UIGraphicsPDFRendererContext
        let page: CGRect
        let margin: CGFloat = 56
        var number: Int
        let name: String?
        var y: CGFloat = .greatestFiniteMagnitude
        var width: CGFloat { page.width - margin * 2 }
        var bottom: CGFloat { page.height - 58 }
        var pageHeight: CGFloat { bottom - margin }
        var cg: CGContext { ctx.cgContext }

        mutating func newPage() {
            footer()
            ctx.beginPage()
            number += 1
            y = margin
        }

        func footer() {
            guard y != .greatestFiniteMagnitude else { return }
            signature(page: page, cg: cg, dark: false,
                      right: ([ReadingDocument.title] + (name.map { [$0] } ?? []) + ["\(number)"]).joined(separator: "  ·  "))
        }

        mutating func ensure(_ h: CGFloat) { if y == .greatestFiniteMagnitude || y + h > bottom { newPage() } }

        mutating func draw(_ s: NSAttributedString, before: CGFloat, indent: CGFloat = 0, keepWithNext: CGFloat = 0) {
            let h = height(s, width - indent)
            if y == .greatestFiniteMagnitude || y + before + h + keepWithNext > bottom { newPage() } else { y += before }
            y = put(s, x: margin + indent, y: y, width: width - indent)
        }

        /// A part's title: eyebrow, serif title, a short green rule. A short part follows on the same page
        /// when more than half of it is left; otherwise it starts a new one.
        mutating func title(_ eyebrowText: String, _ t: String, chartFor houses: Set<Int>? = nil, extras: ReadingDocument.Extras? = nil,
                            alwaysNewPage: Bool = true) {
            if alwaysNewPage || y == .greatestFiniteMagnitude { newPage() } else { y += 44 }
            let top = y
            let mini: CGFloat = 78
            let tw = houses == nil ? width : width - mini - 16
            y = put(eyebrow(eyebrowText, faint), x: margin, y: y, width: tw)
            y = put(text(t, serif(28, .semibold), ink), x: margin, y: y + 4, width: tw)
            if let houses, let extras {
                chart(extras, in: CGRect(x: margin + width - mini, y: top - 4, width: mini, height: mini), cg: cg,
                      line: faint.withAlphaComponent(0.45), lit: houses, litColour: matcha.withAlphaComponent(0.22),
                      labels: false, planetColours: planetLight, labelColour: faint)
                y = max(y, top + mini - 10)
            }
            cg.setFillColor(matcha.cgColor)
            cg.fill(CGRect(x: margin, y: y + 10, width: 28, height: 1.6))
            y += 22
        }

        /// Page 2: who you are. The three that matter most, your signatures in words, and how to read the rest.
        mutating func glance(_ doc: ReadingDocument, glance: Reading.Topic?) {
            let x = doc.extras
            title("Who you are", "Your signatures")
            // Rising, Moon and Sun.
            let gap: CGFloat = 10, tile = (width - gap * 2) / 3
            for (i, b) in x.big3.enumerated() where b.count == 3 {
                let r = CGRect(x: margin + CGFloat(i) * (tile + gap), y: y, width: tile, height: 86)
                cg.setFillColor(paperCard.cgColor)
                cg.addPath(UIBezierPath(roundedRect: r, cornerRadius: 14).cgPath); cg.fillPath()
                var ty = put(eyebrow(b[0], faint), x: r.minX + 14, y: r.minY + 14, width: tile - 28)
                ty = put(text(b[1], serif(20, .semibold), ink), x: r.minX + 14, y: ty + 2, width: tile - 28)
                put(text(b[2], sans(9), muted), x: r.minX + 14, y: ty + 2, width: tile - 28)
            }
            y += 86 + 18
            // The signatures in words: the star, the two zodiacs, the Moon at birth, the soul planet.
            for s in glance?.statements ?? [] { statement(s, doc: doc) }
            y += 6
            // How to read the rest, briefly; the full glossary is at the back.
            let box = CGRect(x: margin, y: y + 22, width: width, height: 0)
            var by = box.minY + 16
            let lines = [ReadingDocument.howToShort[0], ReadingDocument.howToShort[1], "The words used are explained under Keep learning, at the back."]
            let h = lines.reduce(CGFloat(34)) { $0 + height(text($1, sans(9.5), ink), width - 36) + 6 }
            if y + 22 + h > bottom { newPage(); by = y + 16 }
            let panel = CGRect(x: margin, y: by - 16, width: width, height: h)
            cg.setFillColor(paperCard.cgColor)
            cg.addPath(UIBezierPath(roundedRect: panel, cornerRadius: 14).cgPath); cg.fillPath()
            by = put(eyebrow("How to read this", faint), x: margin + 18, y: by, width: width - 36) + 6
            for l in lines { by = put(text(l, sans(9.5), ink), x: margin + 18, y: by, width: width - 36) + 6 }
            y = panel.maxY
        }

        /// A topic: its page, its small lit chart, one big idea first, then the rest.
        /// About how tall a topic will be, to keep a short one whole on the page it starts.
        func estimate(_ t: Reading.Topic, doc: ReadingDocument) -> CGFloat {
            if t.id == "planets" { return 300 + CGFloat((t.statements.count + 1) / 2) * 150 }
            return t.statements.reduce(CGFloat(110 + (t.id == "period" ? 70 : 0))) { sum, s in
                sum + height(text(s.text, sans(10.5), ink), width - 18) + (s.title == nil ? 12 : 34) + (s.timeNote == nil ? 0 : 14)
                    + (doc.includeWhy ? CGFloat(s.facts.count + 1) * 13 : 0)
            }
        }

        mutating func topic(_ t: Reading.Topic, number n: Int, of total: Int, doc: ReadingDocument) {
            let lit: [String: Set<Int>] = [t.id: Set(t.litHouses)]
            // A topic that fits whole follows on the same page; one that doesn't starts a fresh page.
            let need = estimate(t, doc: doc)
            let fits = y != .greatestFiniteMagnitude && need + 44 <= bottom - y
            title("\(Reading.part(of: t.id) ?? t.title)  ·  " + String(format: "%02d", n), t.title, chartFor: t.litHouses.isEmpty ? nil : lit[t.id], extras: t.litHouses.isEmpty ? nil : doc.extras,
                  alwaysNewPage: !fits)
            if t.id == "period", let timeline = doc.extras.timeline { chapters(timeline) }
            if t.id == "planets", !doc.extras.bars.isEmpty {
                draw(text("How much force each planet has", serif(15, .semibold), ink), before: 0, keepWithNext: 150)
                strength(doc.extras.bars)
                y += 10
            }
            // The big idea: the sentence a newcomer most needs from this page.
            let idea = t.idea.flatMap { id in t.statements.first { $0.id == id } }
            if let idea {
                draw(text(idea.text, serif(17, .semibold), ink, leading: 0.22), before: 2)
                statementExtras(idea, doc: doc)
                y += 8
            }
            if t.id == "planets" { cards(t.statements.filter { $0.id != idea?.id }, doc: doc); return }
            for s in t.statements where s.id != idea?.id { statement(s, doc: doc) }
            if let omitted = t.omitted { draw(text(omitted, sans(9), amber), before: 10) }
            if n == total { draw(text(ReadingDocument.closing, sans(8.5), faint), before: 30) }
        }

        mutating func statement(_ s: Reading.Statement, doc: ReadingDocument) {
            if s.source == Reading.placementSource {
                // Approved readings as pull quotes, a bar in the planet's colour.
                let colour = planet(in: s.title ?? "").map { hex(planetLight[$0]!) } ?? matcha
                let label = s.title.map { eyebrow($0, faint) }
                let body = text(s.text, serif(11.5, italic: true), ink, leading: 0.32)
                let h = (label.map { height($0, width - 18) + 4 } ?? 0) + height(body, width - 18)
                ensure(h + 16)
                y += 14
                cg.setFillColor(colour.withAlphaComponent(0.8).cgColor)
                cg.fill(CGRect(x: margin, y: y, width: 2.4, height: h))
                if let label { y = put(label, x: margin + 18, y: y, width: width - 18) + 4 }
                y = put(body, x: margin + 18, y: y, width: width - 18)
            } else {
                if let t = s.title { draw(text(t, serif(12.5, .semibold), ink), before: 14, keepWithNext: 30) }
                draw(text(s.text, sans(10.5), ink), before: s.title == nil ? 10 : 3)
            }
            statementExtras(s, doc: doc)
        }

        mutating func statementExtras(_ s: Reading.Statement, doc: ReadingDocument) {
            if let note = s.timeNote { draw(text(note, sans(8.5), amber), before: 3) }
            if doc.includeWhy {
                for f in s.facts + ["Rule: \(s.source)"] { draw(text("·  \(f)", sans(8), muted), before: 2, indent: 10) }
            }
        }

        /// Your planets as cards, two to a row, each with its colour.
        mutating func cards(_ statements: [Reading.Statement], doc: ReadingDocument) {
            let gap: CGFloat = 12, cw = (width - gap) / 2, pad: CGFloat = 14
            func content(_ s: Reading.Statement) -> (NSAttributedString, NSAttributedString) {
                (text(s.title ?? "", serif(13, .semibold), ink), text(s.text, sans(9.5), ink, leading: 0.32))
            }
            func cardHeight(_ s: Reading.Statement) -> CGFloat {
                let (t, b) = content(s)
                return pad * 2 + 10 + height(t, cw - pad * 2) + 4 + height(b, cw - pad * 2)
            }
            var i = 0
            y += 8
            while i < statements.count {
                let row = Array(statements[i..<min(i + 2, statements.count)])
                let h = row.map(cardHeight).max() ?? 0
                ensure(h + gap)
                for (j, s) in row.enumerated() {
                    let r = CGRect(x: margin + CGFloat(j) * (cw + gap), y: y, width: cw, height: h)
                    cg.setFillColor(paperCard.cgColor)
                    cg.addPath(UIBezierPath(roundedRect: r, cornerRadius: 14).cgPath); cg.fillPath()
                    let colour = planet(in: s.title ?? "").map { hex(planetLight[$0]!) } ?? matcha
                    cg.setFillColor(colour.cgColor)
                    cg.fillEllipse(in: CGRect(x: r.minX + pad, y: r.minY + pad, width: 8, height: 8))
                    let (t, b) = content(s)
                    let ty = put(t, x: r.minX + pad, y: r.minY + pad + 12, width: cw - pad * 2)
                    put(b, x: r.minX + pad, y: ty + 4, width: cw - pad * 2)
                }
                y += h + gap
                i += 2
            }
            if doc.includeWhy {
                for s in statements { draw(text("·  \(s.title ?? ""): \(s.facts.joined(separator: " "))", sans(8), muted), before: 2, indent: 10) }
            }
        }

        /// The planets against their own minimum: a bar to 2.00×, the tick at 1.00×.
        mutating func strength(_ bars: [ReadingDocument.Extras.Bar]) {
            let row: CGFloat = 21
            ensure(CGFloat(bars.count) * row + 34)
            y += 8
            let nameW: CGFloat = 64, valueW: CGFloat = 150
            let trackX = margin + nameW, trackW = width - nameW - valueW - 10
            for b in bars {
                let mid = y + row / 2
                put(text(b.planet, sans(9.5, .medium), ink), x: margin, y: mid - 6.5, width: nameW)
                cg.setFillColor(track.cgColor)
                cg.addPath(UIBezierPath(roundedRect: CGRect(x: trackX, y: mid - 3.5, width: trackW, height: 7), cornerRadius: 3.5).cgPath)
                cg.fillPath()
                cg.setFillColor(hex(planetLight[b.planet] ?? 0x4F6E47).withAlphaComponent(0.85).cgColor)
                cg.addPath(UIBezierPath(roundedRect: CGRect(x: trackX, y: mid - 3.5, width: max(4, trackW * min(1, b.ratio / 2)), height: 7),
                                        cornerRadius: 3.5).cgPath)
                cg.fillPath()
                cg.setFillColor(ink.withAlphaComponent(0.55).cgColor)
                cg.fill(CGRect(x: trackX + trackW / 2 - 0.5, y: mid - 6, width: 1, height: 12))
                let value = NSMutableAttributedString(attributedString: text(String(format: "%.2f×  ", b.ratio), sans(9.5, .semibold), ink))
                value.append(text(b.words, sans(8), muted))
                put(value, x: margin + width - valueW, y: mid - 6.5, width: valueW)
                y += row
            }
            draw(text("The tick is each planet's own classical minimum (1.00×). Strength measures force, not luck.", sans(8), muted), before: 4)
        }

        /// The Mahadashas to scale, coloured by their planet, with today marked.
        mutating func chapters(_ t: ReadingDocument.Extras.Timeline) {
            guard let first = t.chapters.first, let last = t.chapters.last else { return }
            ensure(70)
            y += 24
            let span = last.end - first.start
            let left = margin, w = width
            let x = { (year: Double) in left + CGFloat((year - first.start) / span) * w }
            for c in t.chapters {
                let r = CGRect(x: x(c.start), y: y, width: max(1, x(c.end) - x(c.start) - 1.5), height: 20)
                cg.setFillColor(hex(planetLight[c.lord] ?? 0x4F6E47).withAlphaComponent(0.85).cgColor)
                cg.addPath(UIBezierPath(roundedRect: r, cornerRadius: 3).cgPath); cg.fillPath()
                if r.width > 30 {
                    let abbr = short.first { $0.value == c.lord }?.key ?? ""
                    text(abbr, sans(8, .semibold), .white, align: .center).draw(in: CGRect(x: r.minX, y: r.minY + 5, width: r.width, height: 10))
                }
            }
            if t.now >= first.start && t.now <= last.end {
                let nx = x(t.now)
                cg.setFillColor(ink.cgColor)
                cg.fill(CGRect(x: nx - 0.75, y: y - 7, width: 1.5, height: 34))
                text("Now", sans(7.5, .semibold), ink, align: .center).draw(in: CGRect(x: nx - 20, y: y - 18, width: 40, height: 10))
            }
            text("\(Int(first.start))", sans(7.5), faint).draw(in: CGRect(x: margin, y: y + 24, width: 60, height: 10))
            text("\(Int(last.end))", sans(7.5), faint, align: .right).draw(in: CGRect(x: margin + width - 60, y: y + 24, width: 60, height: 10))
            y += 44
        }

        /// The back: Keep learning (how to read, the words).
        mutating func learn(_ doc: ReadingDocument) {
            title("Keep learning", "Words and numbers")
            for l in ReadingDocument.howToShort { draw(text(l, sans(10), ink), before: 6) }
            y += 10
            // The glossary in two columns.
            let gap: CGFloat = 18, cw = (width - gap) / 2
            let terms = ReadingTables.glossary.map { (text($0.term, serif(11, .semibold), ink), text($0.meaning, sans(8.8), muted)) }
            var i = 0
            while i < terms.count {
                let row = Array(terms[i..<min(i + 2, terms.count)])
                let h = row.map { height($0.0, cw) + 2 + height($0.1, cw) }.max() ?? 0
                ensure(h + 12)
                for (j, t) in row.enumerated() {
                    let x = margin + CGFloat(j) * (cw + gap)
                    let ty = put(t.0, x: x, y: y, width: cw)
                    put(t.1, x: x, y: ty + 2, width: cw)
                }
                y += h + 12
                i += 2
            }
        }
    }
}

private extension NSAttributedString {
    nonisolated var centred: NSAttributedString {
        let m = NSMutableAttributedString(attributedString: self)
        let p = NSMutableParagraphStyle(); p.alignment = .center
        m.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: m.length))
        return m
    }
}
