import SwiftUI
import WatchKit

/// The sizes of the « Séance » page's board at the default text size
/// (maquette `docs/design/seance-montre`, « Tailles »): the same content on a
/// 40 or 41 mm, smaller. Shared by every sport's board and strength's.
///
/// The captions name the sport and the units: at 12–13 pt they read at arm's
/// length, and the sport's figure gives up 1–2 pt to make room (#1328).
enum WatchBoardSize {
    static let isCompact = WKInterfaceDevice.current().screenBounds.width < 180

    static var sportFigure: CGFloat { isCompact ? 30 : 36 }
    static var sessionFigure: CGFloat { isCompact ? 17 : 20 }
    static var caption: CGFloat { isCompact ? 12 : 13 }
}
