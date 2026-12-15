import SwiftUI
import WatchKit

/// The sizes of the « Séance » page's board at the default text size
/// (maquette `docs/design/seance-montre`, « Tailles »): the same content on a
/// 40 or 41 mm, smaller. Shared by every sport's board and strength's.
enum WatchBoardSize {
    static let isCompact = WKInterfaceDevice.current().screenBounds.width < 180

    static var sportFigure: CGFloat { isCompact ? 31 : 38 }
    static var sessionFigure: CGFloat { isCompact ? 17 : 20 }
    static var caption: CGFloat { isCompact ? 10 : 11 }
}
