import SwiftUI

/// Two columns where the width allows, one where it doesn't: what a screen shows on the open Duo or
/// an iPad in landscape instead of one narrow column with margins (Apple's Duo guidance: change the
/// layout's shape rather than letterbox it; use an even number of columns).
///
/// The leading column takes what its controls act on; the trailing column takes the rest. Half open,
/// the columns are the two pages, with the fold between them. Below two columns' width (about 780 pt)
/// or at an accessibility text size, it is the one column every screen had before.
struct Columns<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.foldDivision) private var division
    @State private var frame: CGRect = .zero

    var body: some View {
        ColumnsLayout(twoAllowed: !type.isAccessibilitySize, fold: localFold) {
            VStack(alignment: .leading, spacing: 18) { leading }
            VStack(alignment: .leading, spacing: 18) { trailing }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    }

    /// The fold in this view's coordinates, when it runs top to bottom through the middle.
    private var localFold: ClosedRange<CGFloat>? {
        guard let division, division.height >= division.width else { return nil }
        let minX = division.minX - frame.minX, maxX = division.maxX - frame.minX
        // A page may be narrower than a free column: the fold is a natural gutter.
        guard minX >= ColumnsLayout.minPage, frame.width - maxX >= ColumnsLayout.minPage else { return nil }
        return minX...maxX
    }
}

/// Lays out exactly two subviews: side by side, top aligned, when both get at least `minColumn`;
/// otherwise one above the other.
struct ColumnsLayout: Layout {
    static let minColumn: CGFloat = 380
    static let minPage: CGFloat = 300
    var twoAllowed = true
    /// Where the fold runs, in this layout's coordinates; the columns keep clear of it.
    var fold: ClosedRange<CGFloat>?
    var spacing: CGFloat = 18

    private func columns(_ width: CGFloat) -> (CGRect, CGRect)? {
        guard twoAllowed else { return nil }
        if let fold {
            // Each column keeps a margin from the fold, as from a screen edge.
            return (CGRect(x: 0, y: 0, width: fold.lowerBound - 16, height: 0),
                    CGRect(x: fold.upperBound + 16, y: 0, width: width - fold.upperBound - 16, height: 0))
        }
        let w = (width - spacing) / 2
        guard w >= Self.minColumn else { return nil }
        return (CGRect(x: 0, y: 0, width: w, height: 0), CGRect(x: w + spacing, y: 0, width: w, height: 0))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? 760
        if let (a, b) = columns(width) {
            let h = zip(subviews, [a, b]).map { $0.sizeThatFits(.init(width: $1.width, height: nil)).height }.max() ?? 0
            return CGSize(width: width, height: h)
        }
        let h = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }
        return CGSize(width: width, height: h.reduce(0, +) + spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        if let (a, b) = columns(bounds.width) {
            for (view, col) in zip(subviews, [a, b]) {
                view.place(at: CGPoint(x: bounds.minX + col.minX, y: bounds.minY),
                           proposal: .init(width: col.width, height: nil))
            }
            return
        }
        var y = bounds.minY
        for view in subviews {
            let h = view.sizeThatFits(.init(width: bounds.width, height: nil)).height
            view.place(at: CGPoint(x: bounds.minX, y: y), proposal: .init(width: bounds.width, height: nil))
            y += h + spacing
        }
    }
}
