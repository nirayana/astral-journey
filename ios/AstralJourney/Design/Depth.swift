import SwiftUI

extension EnvironmentValues {
    /// True when chart screens lead with plain meaning and hide the working (`AppModel.depth`).
    @Entry var isSimple = false
}

/// The glossary behind a chart screen's info button.
struct GlossaryList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Words used here")
            ForEach(PlainWords.glossary, id: \.term) { g in
                VStack(alignment: .leading, spacing: 2) {
                    Text(g.term).font(.subheadline.weight(.semibold))
                    Text(g.meaning).font(.footnote).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
