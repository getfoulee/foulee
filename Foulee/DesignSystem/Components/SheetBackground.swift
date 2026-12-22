import SwiftUI

/// Background for `.sheet` and `.fullScreenCover` presentations, mounted via
/// `.presentationBackground` so iOS handles the lifecycle (no re-render during
/// drag-to-dismiss, etc.). The screens' own backdrop since the redesign
/// (#1409): a flat colour, as cheap to composite during a sheet's animation
/// as the gradient it replaces.
struct SheetBackground: View {
    var body: some View {
        Wallpaper()
    }
}
