import AstralEngine
import SwiftUI

/// The one pairing on wide layouts (FB-08): the chart for reference on the left, the reading on
/// the right. Used for "Your chart, explained" and Dashas on iPad and the open iPhone Duo. The
/// reading calls `showInReference` with planet names to light them in the chart.
///
/// Where there isn't room for both at a readable width, and at accessibility text sizes, it's the
/// reading alone, as on a phone.
struct ReferenceSplit<Reading: View>: View {
    @ViewBuilder var reading: Reading
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.foldDivision) private var division
    @State private var highlighted: Set<String> = []

    /// Below this the reading would be squeezed under a readable measure.
    private static var minimumWidth: CGFloat { 760 }

    var body: some View {
        GeometryReader { geo in
            let chart = type.isAccessibilitySize ? nil : model.activeKundli?.vargas["D1"]
            let hinge = bookFold(in: geo)
            if let chart, let hinge {
                // Half-open Duo, held like a book: the chart on the left page, the reading on the
                // right, nothing on the fold.
                HStack(spacing: 0) {
                    ReferencePane(chart: chart, highlighted: $highlighted).frame(width: hinge.minX)
                    Theme.background.frame(width: hinge.width).ignoresSafeArea()
                    linkedReading
                }
            } else if let chart, geo.size.width >= Self.minimumWidth {
                HStack(spacing: 0) {
                    ReferencePane(chart: chart, highlighted: $highlighted)
                        .frame(width: min(max(geo.size.width * 0.4, 320), 480))
                    Divider().ignoresSafeArea(edges: .bottom)
                    linkedReading
                }
            } else {
                reading
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: division)
        // A new person or a new screen starts with nothing lit.
        .onChange(of: model.active?.id) { highlighted = [] }
    }
}

extension ReferenceSplit {
    private var linkedReading: some View {
        reading
            .environment(\.hasReference, true)
            .environment(\.showInReference, ShowInReference { names in
                withAnimation(reduceMotion ? nil : .snappy) { highlighted = Set(names) }
            })
            .frame(maxWidth: .infinity)
    }

    /// The fold in this view's coordinates, when it runs top to bottom with a page of at least
    /// 320 points either side of it.
    private func bookFold(in geo: GeometryProxy) -> CGRect? {
        guard let division else { return nil }
        let origin = geo.frame(in: .global).origin
        let local = division.offsetBy(dx: -origin.x, dy: -origin.y)
        guard local.height >= local.width, local.minX >= 320, geo.size.width - local.maxX >= 320 else { return nil }
        return local
    }
}

/// The left pane: the birth chart, and what the reading has highlighted in it.
private struct ReferencePane: View {
    let chart: VargaChart
    @Binding var highlighted: Set<String>
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Card {
                    CardHeader(title: "Your chart", kicker: "D1 · Rashi")
                    ChartDiagram(chart: chart, style: model.prefs.chartStyle, highlight: highlighted)
                    if !highlighted.isEmpty {
                        HStack(alignment: .firstTextBaseline) {
                            Text(litLine).font(.footnote).foregroundStyle(Theme.muted)
                            Spacer(minLength: 8)
                            Button("Clear") { highlighted = [] }
                                .font(.subheadline.weight(.semibold))
                                .accessibilityLabel("Clear highlighted planets")
                        }
                    }
                }
            }
            // The same margins as a screen, so the chart's card lines up with the reading's first.
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    private var litLine: String {
        let names = ChartDiagram.bodies.filter(highlighted.contains)
        return "Highlighted: " + names.formatted(.list(type: .and))
    }
}

extension EnvironmentValues {
    /// Lights these planets (e.g. ["Moon", "Venus"]) in the reference chart beside the reading. An
    /// empty list clears it. Does nothing where there is no reference pane (phone, folded Duo).
    /// Call it like a function: `showInReference(["Moon", "Venus"])`.
    @Entry var showInReference = ShowInReference { _ in }
    /// True when the reading has the reference chart beside it, so it can offer the taps.
    @Entry var hasReference = false
}

/// The reading's way to light planets in the reference chart (`\.showInReference`).
struct ShowInReference {
    let action: ([String]) -> Void
    func callAsFunction(_ planets: [String]) { action(planets) }
}
