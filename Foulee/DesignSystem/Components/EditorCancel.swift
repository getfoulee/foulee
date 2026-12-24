import SwiftUI

extension View {
    /// « Annuler » of an editor, where the back button was. With unsaved
    /// changes it asks before dropping them, in the words a session is
    /// dropped with (« Abandonner », ADR 0036), and the sheet the editor
    /// lives in no longer closes by a swipe down; with none it closes at once.
    func editorCancel(hasUnsavedChanges: Bool, action: @escaping () -> Void) -> some View {
        modifier(EditorCancel(hasUnsavedChanges: hasUnsavedChanges, action: action))
    }
}

private struct EditorCancel: ViewModifier {
    let hasUnsavedChanges: Bool
    var action: () -> Void

    @State private var isConfirming = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler", role: .cancel) {
                        guard hasUnsavedChanges else { return action() }
                        isConfirming = true
                    }
                }
            }
            .confirmationDialog("Abandonner les modifications ?", isPresented: $isConfirming, titleVisibility: .visible) {
                Button("Abandonner", role: .destructive, action: action)
                Button("Continuer", role: .cancel) {}
            } message: {
                Text("Elles ne seront pas enregistrées.")
            }
            .interactiveDismissDisabled(hasUnsavedChanges)
    }
}
