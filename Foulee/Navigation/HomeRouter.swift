import Dependencies
import FouleeDomain
import Foundation
import Observation

/// A sheet of the home.
nonisolated enum HomeSheet: Equatable, Identifiable {
    /// A figure's statistics.
    case stats(MetricID)
    /// « Quel sport ? ».
    case sportPicker
    case weather
    /// The Bilan (issue #344).
    case recap(RecapRequest)
    /// A session's detail (#1312).
    case outing(OutingDetailRequest)
    case settings
    /// The Hydratation sheet (#1308).
    case hydration
    /// « Sur ma Forerunner » (#1207).
    case garminStart
    /// The « Nouveautés » of a notable version (issue #621).
    case whatsNew(WhatsNewRelease)

    var id: AnyHashable {
        switch self {
        case .stats(let metric): metric
        case .sportPicker: "sportPicker"
        case .weather: "weather"
        case .recap(let request): request
        case .outing(let request): request
        case .settings: "settings"
        case .hydration: "hydration"
        case .garminStart: "garminStart"
        case .whatsNew(let release): "whatsNew.\(release.id)"
        }
    }
}

/// A full screen over the home.
nonisolated enum HomeCover: Hashable, Identifiable {
    /// The iPhone's outing, held by `SessionOwner`.
    case session
    /// The wrist's outing, shown instead of the iPhone's (issue #279).
    case mirror

    var id: Self { self }
}

/// What the home presents: one sheet or one full screen at a time.
nonisolated enum HomePresentation: Equatable {
    case sheet(HomeSheet)
    case cover(HomeCover)
}

/// A session to start once nothing covers the home: a shortcut's (issue
/// #604) or the one a row of « Quel sport ? » started (#1307).
nonisolated struct HomeStart: Equatable {
    /// `nil` when the shortcut named no sport: the last sport starts.
    let activity: SessionActivity?
    /// On the watch, when the picker's button said so.
    var onWatch = false
    /// Asked by a shortcut, which the system donates by itself (issue #608).
    var isShortcut = false
    let askedAt: Date
}

/// Everything the home presents, and what waits for its turn.
///
/// One sheet or one full screen at a time. What is asked while another is up
/// waits in line and opens when that one has closed: a sheet cannot rise from
/// a closing cover, nor a cover from a closing sheet. The home draws `sheet`
/// and `cover`, and reports back when one has appeared and when one is gone.
///
/// A start waits the same way, and for `startMaxAge` at most: a session never
/// starts long after it was asked.
@Observable
final class HomeRouter {
    static let shared = HomeRouter()

    private(set) var sheet: HomeSheet?
    private(set) var cover: HomeCover?
    /// What opens next, first in line first.
    private(set) var queue: [HomePresentation] = []
    /// The start asked while something covers the home.
    private var pendingStart: HomeStart?
    /// Whether the presentation in place has reached the screen: one taken
    /// down before that never reports its dismissal.
    private var hasAppeared = false
    /// When the presentation in place was put up.
    private var shownAt: Date?
    /// What was taken down and has not finished leaving.
    private var closing: HomePresentation?
    /// Whether the wrist records an outing (issue #279).
    private var isWristRecording = false

    @ObservationIgnored
    @Dependency(\.date) private var date

    /// How long a start may wait for the home before it is dropped.
    nonisolated static let startMaxAge: TimeInterval = 10
    /// How long a presentation may take to reach the screen before the next
    /// one asked takes its place.
    nonisolated static let appearMaxWait: TimeInterval = 2

    var presented: HomePresentation? {
        if let sheet { return .sheet(sheet) }
        return cover.map(HomePresentation.cover)
    }

    /// Nothing is over the home. A presentation on its way out counts as
    /// gone: the walk's own refresh lands while its screen closes. What the
    /// review request (issue #580) and the « Nouveautés » (issue #621) wait for.
    var isHomeFrontmost: Bool { presented == nil }

    /// The sheet as the home's `.sheet(item:)` binds it: SwiftUI clears it
    /// when the sheet is swiped away.
    var shownSheet: HomeSheet? {
        get { sheet }
        set { if newValue == nil { close() } }
    }

    /// The full screen as the home's `.fullScreenCover(item:)` binds it.
    var shownCover: HomeCover? {
        get { cover }
        set { if newValue == nil { close() } }
    }

    /// Nothing is up and nothing is leaving: the next one can rise.
    private var isFree: Bool { presented == nil && closing == nil }

    // MARK: Opening and closing

    func open(_ sheet: HomeSheet) {
        open(.sheet(sheet))
    }

    func open(_ cover: HomeCover) {
        open(.cover(cover))
    }

    /// Now when the home is free, after what is up otherwise. Asked twice, it
    /// opens once.
    func open(_ presentation: HomePresentation) {
        guard presented != presentation, !queue.contains(presentation) else { return }
        if stepAsideIfStalled() {
            queue.insert(presentation, at: max(queue.count - 1, 0))
            return advance()
        }
        guard isFree else { return queue.append(presentation) }
        show(presentation)
    }

    /// A presentation that never reached the screen, because the system's own
    /// sheet was over the home when it was put up, say, must not hold the
    /// line for ever: past `appearMaxWait` it goes back last in line, and the
    /// home is free for what is asked now. Returns whether one stepped aside.
    @discardableResult
    private func stepAsideIfStalled() -> Bool {
        guard let presented, !hasAppeared, let shownAt,
              date.now.timeIntervalSince(shownAt) > Self.appearMaxWait else { return false }
        sheet = nil
        cover = nil
        queue.append(presented)
        return true
    }

    /// Takes down what is up. The next in line waits for `dismissed()`.
    func close() {
        guard let presented else { return }
        sheet = nil
        cover = nil
        guard hasAppeared else { return advance() }
        hasAppeared = false
        closing = presented
    }

    /// Closes what is up and opens `next` in its place, before the others.
    func close(thenOpen next: HomePresentation) {
        guard presented != nil else { return open(next) }
        queue.removeAll { $0 == next }
        queue.insert(next, at: 0)
        close()
    }

    /// Closes what is up and starts a session once it is gone.
    func close(thenStart start: HomeStart) {
        pendingStart = start
        close()
    }

    /// The presentation in place is on screen.
    func appeared() {
        guard presented != nil else { return }
        hasAppeared = true
    }

    /// The presentation taken down is gone: the next in line opens. Returns
    /// what closed, `nil` when nothing was leaving.
    @discardableResult
    func dismissed() -> HomePresentation? {
        guard let closed = closing else { return nil }
        closing = nil
        if closed == .cover(.session), isWristRecording {
            // The watch's session takes the place of the iPhone's (#1552),
            // and the detail asked of an outing cut short is not shown.
            queue.removeAll { $0 == .cover(.mirror) || $0.isOutingDetail }
            queue.insert(.cover(.mirror), at: 0)
        }
        advance()
        return closed
    }

    /// Opens the next in line when the home is free. A start that waits goes
    /// first: the home takes it, then calls this again.
    func advance() {
        guard isFree, pendingStart == nil, !queue.isEmpty else { return }
        show(queue.removeFirst())
    }

    private func show(_ presentation: HomePresentation) {
        hasAppeared = false
        shownAt = date.now
        switch presentation {
        case .sheet(let sheet): self.sheet = sheet
        case .cover(let cover): self.cover = cover
        }
    }

    // MARK: Starting a session

    /// A session to start as soon as the home is free. A session already on
    /// screen, or about to be, wins.
    func start(_ start: HomeStart) {
        guard cover == nil, !queue.contains(where: \.isCover) else { return }
        pendingStart = start
        stepAsideIfStalled()
    }

    /// The shortcut's start that waits for the sheet in place to close: the
    /// sheet says so, as nothing else would.
    var waitingShortcut: HomeStart? {
        guard sheet != nil, let start = pendingStart, start.isShortcut else { return nil }
        return start
    }

    /// Forgets a start that waited longer than `startMaxAge` under a sheet,
    /// and what said it waited goes with it.
    func dropExpiredStart() {
        guard let start = pendingStart, date.now.timeIntervalSince(start.askedAt) > Self.startMaxAge else { return }
        pendingStart = nil
        advance()
    }

    /// The start to carry out now, `nil` while something covers the home.
    var dueStart: HomeStart? { isFree ? pendingStart : nil }

    /// Read and clear, so a rebuild of the home does not start twice. A start
    /// that waited longer than `startMaxAge` is dropped, and the line moves on.
    func takeStart() -> HomeStart? {
        guard let start = dueStart else { return nil }
        pendingStart = nil
        guard date.now.timeIntervalSince(start.askedAt) <= Self.startMaxAge else {
            advance()
            return nil
        }
        return start
    }

    // MARK: The two sessions

    /// The iPhone's outing wants its screen, or has left it.
    func sessionChanged(onScreen: Bool) {
        if onScreen {
            open(.session)
        } else if cover == .session {
            close()
        } else {
            queue.removeAll { $0 == .cover(.session) }
        }
    }

    /// The wrist started or ended an outing. Returns whether the iPhone's
    /// own outing must be stopped and saved to step aside (#1552).
    ///
    /// The wrist's end closes its screen on the outcome rather than on the
    /// tap of « Arrêter » (issue #282): the stop still has to fold and save,
    /// and can fail.
    ///
    /// - Parameters:
    ///   - askedFromHere: whether this mirror answers a start asked from the
    ///     iPhone (#911), read only when a mirror begins: then its screen
    ///     opens by itself, as the iPhone's own start would.
    ///   - isSilent: whether the wrist stopped answering without saying the
    ///     outing was over (#1590). Its screen then stays, to say so; the end,
    ///     if it comes, closes it. A wrist heard again counts as a start.
    ///   - isWalking: whether the iPhone holds an outing of its own.
    func wristChanged(isMirroring: Bool, isSilent: Bool = false, askedFromHere: () -> Bool, isWalking: Bool) -> Bool {
        if !isMirroring {
            if cover == .mirror, !isSilent { close() }
            queue.removeAll { $0 == .cover(.mirror) }
        }
        guard isMirroring != isWristRecording else { return false }
        isWristRecording = isMirroring
        guard isMirroring else { return false }
        if askedFromHere() {
            open(.mirror)
            return false
        }
        return isWalking
    }
}

private extension HomePresentation {
    nonisolated var isCover: Bool {
        if case .cover = self { return true }
        return false
    }

    nonisolated var isOutingDetail: Bool {
        if case .sheet(.outing) = self { return true }
        return false
    }
}
