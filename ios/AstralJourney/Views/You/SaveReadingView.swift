import AstralEngine
import SwiftUI
import UIKit

/// Saving "Your chart, explained": a preview of exactly what leaves the app, then a PDF or text.
/// Both are made on the device from the same frozen document; where they go after that is the
/// reader's choice. The name is in for Me and out for anyone else, and always editable; birth
/// details are out unless chosen. Journal, Health and other people are never included.
struct SaveReadingView: View {
    let reading: Reading
    let chart: Kundli
    let shadbala: Shadbala
    let profile: Profile?
    @Environment(\.dismiss) private var dismiss
    @State private var includeName: Bool
    @State private var name: String
    @State private var includeBirth = false
    @State private var includeWhy = false
    @State private var copied = false

    init(reading: Reading, chart: Kundli, shadbala: Shadbala, profile: Profile?) {
        self.reading = reading
        self.chart = chart
        self.shadbala = shadbala
        self.profile = profile
        _includeName = State(initialValue: profile?.relation == .me)
        _name = State(initialValue: profile?.birth.name ?? "")
    }

    private var document: ReadingDocument {
        SaveReading.document(reading, chart: chart, shadbala: shadbala, profile: profile,
                             name: includeName ? name : nil, birth: includeBirth, why: includeWhy)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Name", isOn: $includeName)
                    if includeName {
                        TextField("Name", text: $name).textContentType(.name)
                    }
                    Toggle("Birth date, time and place", isOn: $includeBirth)
                    Toggle("Why each sentence was shown", isOn: $includeWhy)
                } header: {
                    Text("Include")
                } footer: {
                    Text("Made on this device. Once you share it, where it goes is up to you. The birth-time accuracy, the settings and today's date are always included; the birth time itself only if you choose.")
                }
                Section("Preview") {
                    DocumentPreview(document: document)
                }
            }
            .navigationTitle("Save reading")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) { actions }
        }
    }

    private var actions: some View {
        let doc = document
        let file = doc.fileName(day: AppClock.now.dayKey)
        return ViewThatFits(in: .horizontal) {
            HStack { buttons(doc, file) }
            VStack(alignment: .leading) { buttons(doc, file) }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(.bar)
        .sensoryFeedback(.success, trigger: copied)
    }

    @ViewBuilder private func buttons(_ doc: ReadingDocument, _ file: String) -> some View {
        ShareLink(item: ReadingPDF(document: doc, fileName: file), preview: SharePreview(file)) {
            Label("PDF", systemImage: "doc.richtext")
        }
        .buttonStyle(.borderedProminent).foregroundStyle(Theme.onAccent)
        ShareLink(item: doc.plainText, preview: SharePreview(file)) {
            Label("Text", systemImage: "text.alignleft")
        }
        .buttonStyle(.bordered)
        Button {
            UIPasteboard.general.string = doc.plainText
            copied = true
        } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
            .buttonStyle(.bordered)
    }
}

/// The document as the PDF lays it out, small enough to read in the sheet.
private struct DocumentPreview: View {
    let document: ReadingDocument

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .title(let t): Text(t).font(.serif(.title3, weight: .semibold))
                case .meta(let t): Text(t).font(.caption).foregroundStyle(Theme.muted)
                case .section(let t): Text(t).font(.serif(.title3, weight: .semibold)).padding(.top, 14)
                case .topic(let t): Text(t).font(.serif(.headline, weight: .semibold)).padding(.top, 10)
                case .heading(let t): Text(t).font(.subheadline.weight(.semibold)).padding(.top, 4)
                case .statement(let t): Text(t).font(.subheadline)
                case .note(let t): Text(t).font(.caption).foregroundStyle(Theme.warning)
                case .why(let t): Text("· \(t)").font(.caption2).foregroundStyle(Theme.muted)
                case .term(let term, let meaning):
                    (Text("\(term): ").fontWeight(.semibold) + Text(meaning)).font(.caption)
                case .strength(let bars):
                    ForEach(bars, id: \.planet) { b in
                        HStack(spacing: 8) {
                            Text(b.planet).font(.caption).frame(width: 64, alignment: .leading)
                            RatioBar(ratio: b.ratio, color: Theme.planet(b.planet).opacity(0.75))
                            Text(String(format: "%.2f×", b.ratio)).font(.caption.monospacedDigit())
                        }
                    }
                case .chapters(let t):
                    Text("Chapters: " + t.chapters.map { "\($0.lord) \(Int($0.start))–\(Int($0.end))" }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(Theme.muted)
                case .closing(let t): Text(t).font(.caption).foregroundStyle(Theme.faint).padding(.top, 8)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
    }
}

/// Builds the saved document from the reading and the reader's choices.
enum SaveReading {
    /// The day the reading's rules were approved, printed so a saved copy can be traced to its wording.

    static func document(_ reading: Reading, chart: Kundli, shadbala: Shadbala, profile: Profile?,
                         name: String?, birth: Bool, why: Bool) -> ReadingDocument {
        let b = profile?.birth
        let accuracy = profile?.timeAccuracy ?? .exact
        let birthLine: String? = birth ? b.map { b in
            let date = Date.fromDayKey(String(format: "%04d-%02d-%02d", b.year, b.month, b.day))?
                .formatted(.dateTime.day().month(.wide).year()) ?? "\(b.day)/\(b.month)/\(b.year)"
            let time = accuracy == .unknown ? nil : String(format: "%02d:%02d", b.hour, b.minute)
            return ([date] + (time.map { [$0] } ?? []) + (b.place.isEmpty ? [] : [b.place])).joined(separator: ", ")
        } : nil
        let timeLine = switch accuracy {
        case .exact: "Birth time: exact."
        case .approx: "Birth time: approximate, within about an hour either way."
        case .rectified: "Birth time: rectified."
        case .unknown: "Birth time: unknown. Noon is used, and what rests on the rising sign is left out."
        }
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let ayanamsa = (b?.ayanamsa ?? "lahiri").capitalized
        let now = AppClock.now
        return ReadingDocument(name: name, birthLine: birthLine, timeLine: timeLine,
                               settingsLine: "\(ayanamsa) ayanamsa · Astral Journey \(version)",
                               asOf: "As of \(now.formatted(.dateTime.day().month(.wide).year()))",
                               reading: reading, includeWhy: why,
                               extras: AstralEngine.readingExtras(for: chart, shadbala: shadbala,
                                                                  birthShown: birth, at: now))
    }
}

/// The PDF, made when the share sheet asks for it, in the temporary directory under its file name.
nonisolated struct ReadingPDF: Transferable {
    let document: ReadingDocument
    let fileName: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { pdf in
            let url = URL.temporaryDirectory.appendingPathComponent(pdf.fileName + ".pdf")
            try ReadingPDFRenderer.data(pdf.document).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
