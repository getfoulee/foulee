import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// A call that failed (issue #1301): what did not happen and what to do, the
/// system's reason small underneath for a bug report, and the button that
/// opens where it is fixed.
struct FailureNoticeView: View {
    let notice: FailureNotice
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 6) {
            VStack(alignment: alignment, spacing: 2) {
                Text(verbatim: notice.message)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.danger)
                if let detail = notice.shownDetail {
                    Text(verbatim: detail)
                        .font(FouleeFont.caption)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
            }
            .multilineTextAlignment(alignment == .center ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            if let remedy = notice.remedy {
                RemedyButton(remedy: remedy)
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }
}

#Preview {
    VStack(spacing: 20) {
        FailureNoticeView(notice: FailureNotice(.save, cause: .denied, detail: "Authorization is not determined"))
        FailureNoticeView(notice: FailureNotice(.delete, cause: .other), alignment: .center)
    }
    .padding()
}
