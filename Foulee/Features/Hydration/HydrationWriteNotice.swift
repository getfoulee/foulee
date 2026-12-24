import FouleeDesignSystem
import SwiftUI

/// Why a glass did not count: `dietaryWater` refused in Santé (banner and
/// link to Santé) or a failed save (#1449). Shown above the buttons that log
/// water, on the home card and in the Hydratation sheet alike, so a tap that
/// writes nothing is never silent where it was made.
struct HydrationWriteNotice: View {
    let store: HydrationStore

    var body: some View {
        if store.writeDenied {
            DegradedBanner(state: .waterWriteDenied)
        } else if let failure = store.lastError {
            FailureNoticeView(notice: failure)
                .padding(12)
                .fouleeGlass(cornerRadius: FouleeRadius.inner)
        }
    }
}
