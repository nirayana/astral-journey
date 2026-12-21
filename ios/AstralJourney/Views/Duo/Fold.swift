import SwiftUI

/// How the iPhone Duo's hinge is set, for layouts that change with it (a partly folded device can
/// stand like a book or a tent). `.flat` on every device without a hinge.
enum Fold: Equatable, Sendable {
    case flat, closed, partlyOpen, open
}

extension EnvironmentValues {
    @Entry var fold: Fold = .flat
    /// Where the screen folds, in global coordinates, while the Duo is partly open (a book). Nil
    /// when flat, closed, or on a device without a fold. Layouts put their pages either side of it.
    @Entry var foldDivision: CGRect? = nil
}

extension View {
    /// Publishes the hinge to the environment. Apply once, at the root.
    func observingFold() -> some View { modifier(FoldObserver()) }
}

private struct FoldObserver: ViewModifier {
    @State private var fold: Fold = .flat
    @State private var division: CGRect?

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content
                .environment(\.fold, fold)
                .environment(\.foldDivision, division)
                .background {
                    GeometryReader { geo in
                        let origin = geo.frame(in: .global).origin
                        let active = fold == .partlyOpen
                            ? geo.reservedRegions(kind: .division).first(where: \.isActive)?.frame
                                .offsetBy(dx: origin.x, dy: origin.y)
                            : nil
                        Color.clear.onChange(of: active, initial: true) { _, new in division = new }
                    }
                }
                #if DEBUG
                .overlay(alignment: .bottomLeading) {
                    if ProcessInfo.processInfo.arguments.contains("-AJFoldProbe") {
                        GeometryReader { geo in
                            let r = geo.reservedRegions(kind: .division, options: .includeInactive)
                                .map { "\(Int($0.frame.minX)),\(Int($0.frame.minY)) \(Int($0.frame.width))x\(Int($0.frame.height)) \($0.isActive ? "on" : "off")" }
                            Text("fold \(String(describing: fold)) · \(Int(geo.size.width))x\(Int(geo.size.height)) · \(r.joined(separator: "; "))")
                                .font(.caption.bold()).padding(6).background(.yellow)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                    }
                }
                #endif
                .onHingeChange { _, new in
                    guard let hinge = new.hinge else { fold = .flat; return }
                    switch hinge.status {
                    case .closed: fold = .closed
                    case .partiallyOpen: fold = .partlyOpen
                    case .fullyOpen: fold = .open
                    default: fold = .flat
                    }
                }
        } else {
            content
        }
    }
}
