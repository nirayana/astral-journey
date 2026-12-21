import SwiftUI

/// The calm white card every screen is built from.
struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.border, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
    }
}

/// Small caps label above a card title.
struct Eyebrow: View {
    let text: String
    var color: Color = Theme.muted
    init(_ text: String, color: Color = Theme.muted) {
        self.text = text
        self.color = color
    }
    var body: some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

struct CardHeader: View {
    let title: String
    var kicker: String?
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        // At the accessibility sizes the kicker goes under the title, so neither breaks mid-word.
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                if let kicker { Eyebrow(kicker, color: Theme.faint) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.serif(.title3, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer(minLength: 8)
                if let kicker { Eyebrow(kicker, color: Theme.faint) }
            }
        }
    }
}

/// A screen: warm background, generous margins and a serif title. What the screen is
/// for lives behind an info button, so the page itself stays uncluttered.
struct Screen<Content: View>: View {
    let title: String
    var about: String?
    /// Keeps the scroll position under this key (`AppModel.scrollOffsets`), so a fold of the Duo
    /// keeps your place.
    var scrollKey: String?
    /// Adds the glossary of chart terms behind the info button.
    var glossary = false
    /// The column's widest measure, centred on wide layouts. Reading screens ask for 640 pt (about
    /// 70 characters); screens whose content gains from width keep 760.
    var maxWidth: CGFloat = 760
    @ViewBuilder var content: Content
    @Environment(\.fold) private var fold

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if fold != .flat {
                    Text(title).font(.largeTitle.weight(.bold)).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                content
            }
                .frame(maxWidth: maxWidth)
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
        }
        .rememberingScroll(scrollKey)
        .background(Theme.background.ignoresSafeArea())
        .screenChrome(title: title, about: about, glossary: glossary)
    }
}

extension Screen {
    /// A screen written in two parts: side by side where two readable columns fit (split at the
    /// fold on a half-open Duo), otherwise the first part above the second (`Columns`). Scroll
    /// position is kept by title, so a fold keeps your place.
    init<Primary: View, Secondary: View>(
        title: String, about: String? = nil, maxWidth: CGFloat = 1240,
        @ViewBuilder _ primary: () -> Primary, @ViewBuilder secondary: () -> Secondary
    ) where Content == Columns<Primary, Secondary> {
        self.init(title: title, about: about, scrollKey: title, maxWidth: maxWidth) {
            Columns { primary() } trailing: { secondary() }
        }
    }
}

extension View {
    /// The title and the "about" info button every screen shares.
    func screenChrome(title: String, about: String?, glossary: Bool = false) -> some View {
        modifier(ScreenChrome(title: title, about: about, glossary: glossary))
    }
}

private struct ScreenChrome: ViewModifier {
    let title: String
    let about: String?
    let glossary: Bool
    @State private var showAbout = false
    @Environment(\.fold) private var fold

    func body(content: Content) -> some View {
        content
            // The Duo puts a title in the bar beside the buttons, where a long one is cut off;
            // there `Screen` shows it at the top of the page instead.
            .navigationTitle(fold == .flat ? title : "")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if let about {
                        Button { showAbout = true } label: { Label("About \(title)", systemImage: "info.circle") }
                            .labelStyle(.iconOnly)
                            .help(about)
                            .popover(isPresented: $showAbout) {
                                if glossary {
                                    ScrollView {
                                        VStack(alignment: .leading, spacing: 14) {
                                            Text(about).font(.callout).fixedSize(horizontal: false, vertical: true)
                                            Divider()
                                            GlossaryList()
                                        }
                                        .frame(width: 300, alignment: .leading)
                                        .padding()
                                    }
                                    .frame(maxHeight: 480)
                                    .presentationCompactAdaptation(.popover)
                                } else {
                                    Text(about)
                                        .font(.callout)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(width: 280, alignment: .leading)
                                        .padding()
                                        .presentationCompactAdaptation(.popover)
                                }
                            }
                    }
                }
            }
    }
}

struct PlanetGlyph: View {
    let planet: String
    var size: CGFloat = 34
    var body: some View {
        Text(Theme.glyph(planet))
            .font(.system(size: size * 0.5))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Theme.planet(planet), in: Circle())
            .accessibilityLabel(planet)
    }
}

struct Chip: View {
    let text: String
    var selected = false
    var color: Color = Theme.matcha
    var body: some View {
        Text(text)
            .font(.footnote.weight(selected ? .semibold : .regular))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(selected ? Theme.onAccent : Theme.ink)
            .background(selected ? color : Theme.secondary, in: Capsule())
    }
}

/// A row of selectable chips.
struct ChipPicker<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(options, id: \.0) { value, label in
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) { selection = value }
                } label: {
                    Chip(text: label, selected: selection == value)
                }
                .buttonStyle(.plain)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Wraps children onto new lines, like CSS flex-wrap.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal: proposal, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(proposal: ProposedViewSize(width: bounds.width, height: nil), subviews: subviews) {
            var x = bounds.minX
            for index in row.items {
                let size = fitted(subviews[index], within: bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row { var items: [Int] = []; var y: CGFloat = 0; var width: CGFloat = 0; var height: CGFloat = 0 }

    /// Its natural size, unless that's wider than the row: then it wraps to the row's width, so a
    /// long chip at a large text size never runs off the edge.
    private func fitted(_ view: LayoutSubview, within width: CGFloat) -> CGSize {
        let natural = view.sizeThatFits(.unspecified)
        guard width.isFinite, natural.width > width else { return natural }
        return view.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> [Row] {
        let maxWidth = proposal.width ?? .infinity
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = fitted(subviews[index], within: maxWidth)
            if !rows[rows.count - 1].items.isEmpty && rows[rows.count - 1].width + spacing + size.width > maxWidth {
                let last = rows[rows.count - 1]
                rows.append(Row(y: last.y + last.height + spacing))
            }
            var row = rows[rows.count - 1]
            row.width += (row.items.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.items.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

/// A thin horizontal bar, 0…1.
struct Meter: View {
    let value: Double
    var color: Color = Theme.matcha
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.secondary)
                Capsule().fill(color).frame(width: max(height, geo.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: height)
    }
}

/// Tone dot + label, used for findings and alerts.
struct ToneBadge: View {
    let tone: String
    var label: String?
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(Theme.tone(tone)).frame(width: 7, height: 7)
            Text((label ?? tone).capitalized).font(.caption.weight(.medium)).foregroundStyle(Theme.tone(tone))
        }
    }
}

/// An empty or loading state with a line of explanation.
struct Placeholder: View {
    let symbol: String
    let title: String
    var message: String?
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(Theme.matcha)
            Text(title).font(.serif(.title3, weight: .semibold))
            if let message {
                Text(message).font(.callout).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

extension View {
    /// Mark a destination that is still computing.
    func computing(_ busy: Bool) -> some View {
        overlay {
            if busy {
                ProgressView().controlSize(.large).padding(24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}

/// A date badge beside its text, stacked above it at accessibility text sizes so titles aren't
/// squeezed into a narrow column.
struct BadgeRow<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        // Plain stacks, not AnyLayout: the layout container truncated titles at normal sizes.
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) { content }
        } else {
            HStack(alignment: .top, spacing: spacing) { content }
        }
    }
}

/// Two views side by side when the width it gets allows, else one above the other. At
/// accessibility text sizes, always stacked.
struct SideBySide<Content: View>: View {
    var minWidth: CGFloat
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var type
    @State private var width: CGFloat = 0

    var body: some View {
        Group {
            if width >= minWidth && !type.isAccessibilitySize {
                HStack(alignment: .top, spacing: 18) { content }
            } else {
                VStack(spacing: 18) { content }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

extension View {
    /// Keeps a scroll view's position in `AppModel.scrollOffsets` under `key`, and restores it when
    /// the view appears, as it does after a fold swaps layouts. No-op without a key.
    func rememberingScroll(_ key: String?) -> some View { modifier(RememberedScroll(key: key)) }
}

private struct RememberedScroll: ViewModifier {
    let key: String?
    @Environment(AppModel.self) private var model
    @State private var position = ScrollPosition(edge: .top)
    /// Records nothing until the saved place is restored: a new layout first reports the top.
    @State private var restored = false
    #if DEBUG
    /// Debug-only `-AJScrollY <points>`: every screen opens scrolled that far down, so a long
    /// screen can be captured page by page without touch input.
    private static let captureY = CGFloat(UserDefaults.standard.double(forKey: "AJScrollY"))
    /// `-AJScrollDelay <ms>`: wait longer before scrolling, for screens that load slowly.
    private static let captureDelay = max(1500, UserDefaults.standard.integer(forKey: "AJScrollDelay"))
    #else
    private static let captureDelay = 0
    private static let captureY: CGFloat = 0
    #endif

    func body(content: Content) -> some View {
        if let key = key ?? (Self.captureY > 0 ? "capture" : nil) {
            content
                .scrollPosition($position)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                    if restored { model.scrollOffsets[key] = max(0, y) }
                }
                .task {
                    let saved = Self.captureY > 0 ? Self.captureY : model.scrollOffsets[key] ?? 0
                    if saved > 0 {
                        // After the first layout, so there's content to scroll to.
                        try? await Task.sleep(for: .milliseconds(Self.captureY > 0 ? Self.captureDelay : 80))
                        position.scrollTo(y: saved)
                    }
                    restored = true
                }
        } else {
            content
        }
    }
}
