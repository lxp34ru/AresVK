import UIKit
import SwiftUI
import Translation

@available(iOS 17.4, *)
private struct AresTranslationSheet: View {
    let source: String
    @Environment(\.dismiss) private var dismiss
    @State private var showTranslation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(source)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .textSelection(.enabled)
                    .translationPresentation(isPresented: $showTranslation, text: source)
            }
            .navigationTitle("Перевести текст")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Перевести") { showTranslation = true }
                }
            }
        }
        // Do not request translation or language downloads until this sheet
        // has been opened explicitly. The system UI handles language choice.
    }
}

@objc(AresTranslationBridge)
@MainActor
final class AresTranslationBridge: NSObject {
    @objc(controllerForText:)
    static func controller(forText text: String) -> UIViewController? {
        guard #available(iOS 17.4, *),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.utf16.count <= 12000,
              !text.unicodeScalars.contains(where: { $0.value == 0 }) else {
            return nil
        }
        let controller = UIHostingController(rootView: AresTranslationSheet(source: text))
        controller.modalPresentationStyle = .pageSheet
        return controller
    }
}
