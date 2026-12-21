import AstralEngine
import SwiftUI

/// The chart, full screen. Opened from any chart card, on every device.
///
/// Where the screen is wider than tall (the open iPhone Duo, iPad in landscape) the chart takes the
/// full height on the left and the details sit on the right; half open, those are the two pages of
/// the book, with nothing on the fold. Where it is taller (the folded Duo, iPhone, iPad upright)
/// the chart takes the full width and the details follow below.
struct ChartCanvas: View {
    let chart: Kundli
    /// The division shown; shared with the screen that opened it, so closing keeps the choice.
    @Binding var code: String
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.foldDivision) private var division
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var focus: String?

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let wide = geo.size.width > geo.size.height * 1.15 && !type.isAccessibilitySize
                if wide {
                    let fold = pageFold(in: geo)
                    // As tall as the screen allows, leaving the details a readable column.
                    let left = fold?.minX ?? min(geo.size.height, geo.size.width - 340)
                    HStack(spacing: 0) {
                        board(side: min(geo.size.height, left) - 24)
                            .frame(width: left, height: geo.size.height, alignment: .top)
                        if let fold { Theme.background.frame(width: fold.width) }
                        ScrollView { details.padding(.horizontal, 16).padding(.bottom, 24) }
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            board(side: geo.size.width - 24).frame(maxWidth: .infinity)
                            details
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 24)
                    }
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .onChange(of: code) { focus = nil }
    }

    private var varga: VargaChart { chart.vargas[code] ?? chart.vargas["D1"]! }
    private var title: String { "\(varga.code) · \(varga.title)" }

    /// The chart on its own card, as large as the side allows.
    private func board(side: CGFloat) -> some View {
        ChartDiagram(chart: varga, style: model.prefs.chartStyle, selection: $focus)
            .id(code)
            .transition(reduceMotion ? .identity : .opacity)
            .padding(12)
            .frame(width: max(side, 0), height: max(side, 0))
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.border, lineWidth: 0.5))
            .frame(maxWidth: .infinity)
    }

    /// The division picker, what a tapped planet does, then the table.
    private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Varga.codes, id: \.self) { c in
                        Button { withAnimation(reduceMotion ? nil : .snappy) { code = c } } label: { Chip(text: c, selected: code == c) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(chart.vargas[c].map { "\(c), \($0.title)" } ?? c)
                    }
                }
            }
            .mask {
                HStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 28)
                }
            }
            Picker("Style", selection: Binding(get: { model.prefs.chartStyle }, set: { model.prefs.chartStyle = $0 })) {
                Text("North").tag(Preferences.ChartStyle.north)
                Text("South").tag(Preferences.ChartStyle.south)
            }
            .pickerStyle(.segmented)
            Text(varga.description).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
            Group {
                if let focus { ChartDiagram.focusLine(focus, in: varga) } else {
                    Text("\(varga.ascendantSign) rising · tap a planet for its position and aspects")
                }
            }
            .font(.subheadline).foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(reduceMotion ? .identity : .opacity)
            ChartTable(chart: chart, code: code)
        }
    }

    /// The fold in this view's coordinates, when it runs top to bottom with room either side.
    private func pageFold(in geo: GeometryProxy) -> CGRect? {
        guard let division else { return nil }
        let origin = geo.frame(in: .global).origin
        let local = division.offsetBy(dx: -origin.x, dy: -origin.y)
        guard local.height >= local.width, local.minX >= 280, geo.size.width - local.maxX >= 280 else { return nil }
        return local
    }
}

/// The button on a chart card that opens it full screen. A division picked there comes back to
/// the card that opened it.
struct ChartCanvasButton: View {
    let chart: Kundli
    @Binding var code: String
    @Environment(AppModel.self) private var model
    @State private var opened = false

    var body: some View {
        Button {
            opened = true
            model.fullChart = code
        } label: {
            Label("Full screen", systemImage: "arrow.up.left.and.arrow.down.right")
                .labelStyle(.iconOnly)
                .font(.subheadline.weight(.semibold))
                .frame(width: 32, height: 32)
                .background(Theme.secondary, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.matchaDark)
        .accessibilityHint("Shows the chart as large as the screen allows")
        .onChange(of: model.fullChart) { _, new in
            if let new, opened { code = new } else if new == nil { opened = false }
        }
    }
}
