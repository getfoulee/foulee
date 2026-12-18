import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// A session the home opens in its own sheet (#1312): the one its « Dernière
/// sortie » card holds, or the one « Voir le détail » asks for by its clock at
/// the end of a session.
nonisolated enum OutingDetailRequest: Hashable, Identifiable {
    case outing(WorkoutSummary)
    case finished(DateInterval)

    var id: Self { self }
}

/// A session's detail in a sheet of its own, with its own stack (#1312):
/// closing it comes back to the home, not to a Bilan nobody asked for.
///
/// The session that just finished is looked for in the home's read: kept
/// until a read has it, read again a few times while Santé saves it, and only
/// then said missing.
struct OutingDetailScreen: View {
    let request: OutingDetailRequest
    var onClose: () -> Void

    /// Reads of Santé before the session is said missing, `retryDelay` apart.
    static let reads = 4
    static let retryDelay = Duration.seconds(2)

    private let store = RecapStore.home
    @Dependency(\.continuousClock) private var clock
    @State private var found: WorkoutSummary?
    @State private var isMissing = false

    private var outing: WorkoutSummary? {
        if case .outing(let outing) = request { return outing }
        return found
    }

    var body: some View {
        NavigationStack {
            Group {
                if let outing {
                    WorkoutDetailSheet(summary: outing, merging: store.mergeOptions(for: outing, onChange: onClose)) {
                        Task { await store.reload() }
                    }
                } else if isMissing {
                    missing
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Fermer", systemImage: FouleeIcon.close, action: onClose)
                }
            }
        }
        .presentationBackground { SheetBackground() }
        .task { await find() }
    }

    private var missing: some View {
        ContentUnavailableView {
            Label("Séance pas encore dans Santé", systemImage: FouleeIcon.heart)
        } description: {
            Text("Rouvre-la depuis l'accueil dans un instant.")
        }
    }

    /// The session that just finished, once a read of the home has it.
    private func find() async {
        guard case .finished(let interval) = request else { return }
        let week = RecapPeriod.containing(interval.start, .week)
        var reads = 0
        while true {
            switch OutingDay.step(toward: interval, in: store.content(for: week)?.outings, isRead: reads >= Self.reads) {
            case .open(let outing):
                found = outing
                return
            case .drop:
                isMissing = true
                return
            case .wait:
                if reads > 0 { try? await clock.sleep(for: Self.retryDelay) }
                guard !Task.isCancelled else { return }
                await store.reload()
                reads += 1
            }
        }
    }
}

extension View {
    /// The home's session detail, in its own sheet (#1312).
    func outingDetailSheet(item: Binding<OutingDetailRequest?>, colorScheme: ColorScheme?) -> some View {
        sheet(item: item) { request in
            OutingDetailScreen(request: request) { item.wrappedValue = nil }
                .preferredColorScheme(colorScheme)
        }
    }
}
