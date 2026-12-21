import AstralEngine
import SwiftUI
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Questions about your chart, answered by Apple's on-device model: free, private and offline.
/// On a capable device without Apple Intelligence on, or still downloading, it says what's needed.
struct AskSkyCard: View {
    let chart: Kundli
    @Environment(AppModel.self) private var model

    var body: some View {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                AskSky(chart: chart, accuracy: model.active?.timeAccuracy, today: model.daily?.today)
                    .id(model.active?.id)
            case .unavailable(.appleIntelligenceNotEnabled):
                unavailable("Turn on Apple Intelligence in Settings to ask about your chart on this device. Your chart and its explanations are all here either way.")
            case .unavailable(.modelNotReady):
                unavailable("Apple Intelligence is still getting ready. Questions on this device will appear here when it is.")
            default:
                // A device that can't run the model: say nothing; sharing with any AI still works.
                EmptyView()
            }
        }
        #endif
    }

    private func unavailable(_ message: String) -> some View {
        Card {
            CardHeader(title: "Ask the sky", kicker: "On device")
            Text(message).font(.subheadline).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
private struct AskSky: View {
    let chart: Kundli
    let accuracy: TimeAccuracy?
    let today: DayWindows?
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var question = ""
    @State private var asked = ""
    @State private var answer = ""
    @State private var asking = false
    @State private var session: LanguageModelSession?
    @State private var sessionContext = ""
    @FocusState private var focused: Bool

    private let starters = ["What is my strongest gift?", "What is this period asking of me?", "How should I use today?"]

    var body: some View {
        Card {
            CardHeader(title: "Ask the sky", kicker: "On device")
            if answer.isEmpty && !asking {
                FlowLayout(spacing: 8) {
                    ForEach(starters, id: \.self) { s in
                        Button { ask(s) } label: { Chip(text: s) }.buttonStyle(.plain)
                    }
                }
            } else {
                Text(asked).font(.subheadline.weight(.semibold))
                Text(answer.isEmpty ? " " : answer)
                    .font(.subheadline)
                    .contentTransition(reduceMotion ? .identity : .opacity)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: answer)
            }
            HStack(alignment: .bottom) {
                TextField("Ask anything about your chart", text: $question, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($focused)
                    .submitLabel(.send)
                    .onSubmit { ask(question) }
                    .padding(10)
                    .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 12))
                Button { ask(question) } label: {
                    if asking { ProgressView().frame(width: 30, height: 30) } else {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 30))
                    }
                }
                .disabled(asking || question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Ask")
            }
        }
    }

    private func instructions(strength: ChartStrength) -> String {
        """
        You are the guide inside Astral Journey, a Vedic astrology app. Answer in two to four short, warm, plain sentences. \
        Describe tendencies, never fixed fate. Never suggest remedies, gemstones, rituals or purchases, and never give \
        medical, legal or financial advice. Use only the facts below; if something isn't there, say so.

        \(AIContext.chart(chart, accuracy: accuracy, strength: strength))
        \(today.map { "Today: " + AIContext.today($0) } ?? "")
        """
    }

    private func ask(_ text: String) {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !asking else { return }
        asked = q
        question = ""
        answer = ""
        asking = true
        focused = false
        Task {
            let strength = await model.strength(for: chart)
            let context = instructions(strength: strength)
            if session == nil || sessionContext != context {
                session = LanguageModelSession(instructions: context)
                sessionContext = context
            }
            do {
                for try await snapshot in session!.streamResponse(to: q) { answer = snapshot.content }
            } catch let error as LanguageModelSession.GenerationError {
                switch error {
                case .exceededContextWindowSize:
                    session = nil
                    answer = "That conversation got long. Ask again to start fresh."
                case .guardrailViolation:
                    answer = "I can't answer that one. Try asking another way."
                default:
                    answer = "Apple Intelligence isn't ready yet. Try again in a moment."
                }
            } catch {
                answer = "Apple Intelligence isn't ready yet. Try again in a moment."
            }
            asking = false
        }
    }
}
#endif
