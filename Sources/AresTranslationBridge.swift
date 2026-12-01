import UIKit
import SwiftUI
import Translation

private enum AresLanguagePreference {
    static let key = "AresVK.TranslationLanguage.v1"
    static func valid(_ value: String) -> Bool {
        guard !value.isEmpty, value.utf8.count <= 48 else { return false }
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        guard (2...3).contains(parts[0].count), parts.count <= 5,
              parts[0].utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) }) else { return false }
        return parts.allSatisfy { part in
            (1...8).contains(part.count) && part.utf8.allSatisfy {
                (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0)
            }
        }
    }
    static var selected: String? {
        guard let value = UserDefaults.standard.object(forKey: key) as? String, valid(value) else { return nil }
        return value
    }
    static func title(_ code: String?) -> String {
        guard let code else { return "Автоматически" }
        return Locale(identifier: "ru").localizedString(forIdentifier: code) ?? code
    }
}

@available(iOS 18.0, *)
private struct AresLanguageSettings: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected = AresLanguagePreference.selected
    @State private var languages: [String] = []
    @State private var loaded = false

    private func choose(_ code: String?) {
        if let code, !languages.contains(code) { return }
        if let code {
            UserDefaults.standard.set(code, forKey: AresLanguagePreference.key)
        } else {
            UserDefaults.standard.removeObject(forKey: AresLanguagePreference.key)
        }
        selected = code
        dismiss()
    }

    var body: some View {
        NavigationStack {
            List {
                Button { choose(nil) } label: { option(nil) }
                if !loaded {
                    ProgressView()
                } else if languages.isEmpty {
                    Text("Список языков недоступен. Можно оставить автоматический выбор.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(languages, id: \.self) { code in
                        Button { choose(code) } label: { option(code) }
                    }
                }
            }
            .navigationTitle("Язык перевода")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Готово") { dismiss() } } }
            .task {
                let supported = await LanguageAvailability().supportedLanguages
                guard !Task.isCancelled else { return }
                languages = Array(Set(supported.map(\.minimalIdentifier).filter(AresLanguagePreference.valid)))
                    .sorted { AresLanguagePreference.title($0).localizedStandardCompare(AresLanguagePreference.title($1)) == .orderedAscending }
                loaded = true
            }
        }
    }

    private func option(_ code: String?) -> some View {
        HStack {
            Text(AresLanguagePreference.title(code)).foregroundStyle(.primary)
            Spacer()
            if selected == code { Image(systemName: "checkmark") }
        }
    }
}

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
                ToolbarItem(placement: .cancellationAction) { Button("Готово") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Перевести") { showTranslation = true } }
            }
        }
    }
}

@available(iOS 18.0, *)
private struct AresPreferredTranslationSheet: View {
    let source: String
    let target: String
    @Environment(\.dismiss) private var dismiss
    @State private var configuration: TranslationSession.Configuration?
    @State private var result: String?
    @State private var failed = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(source).textSelection(.enabled)
                    if busy { ProgressView() }
                    if let result {
                        Divider()
                        Text(result).textSelection(.enabled)
                    }
                    if failed {
                        Text("Не удалось перевести текст. Проверьте доступность языков или повторите попытку.")
                            .foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .navigationTitle(AresLanguagePreference.title(target))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Готово") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Перевести") {
                        busy = true
                        failed = false
                        result = nil
                        if configuration == nil {
                            configuration = TranslationSession.Configuration(source: nil, target: Locale.Language(identifier: target))
                        } else {
                            configuration?.invalidate()
                        }
                    }.disabled(busy)
                }
            }
            .translationTask(configuration) { session in
                do {
                    let response = try await session.translate(source)
                    guard !Task.isCancelled else { return }
                    result = response.targetText
                    busy = false
                } catch {
                    guard !Task.isCancelled else { return }
                    failed = true
                    busy = false
                }
            }
        }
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
        let controller: UIViewController
        if #available(iOS 18.0, *), let target = AresLanguagePreference.selected {
            controller = UIHostingController(rootView: AresPreferredTranslationSheet(source: text, target: target))
        } else {
            controller = UIHostingController(rootView: AresTranslationSheet(source: text))
        }
        controller.modalPresentationStyle = .pageSheet
        return controller
    }

    @objc(languageSettingsController)
    static func languageSettingsController() -> UIViewController? {
        guard #available(iOS 18.0, *) else { return nil }
        let controller = UIHostingController(rootView: AresLanguageSettings())
        controller.modalPresentationStyle = .pageSheet
        return controller
    }

    @objc(preferredLanguage)
    static func preferredLanguage() -> String? { AresLanguagePreference.selected }

    @objc(preferredLanguageTitle)
    static func preferredLanguageTitle() -> String { AresLanguagePreference.title(AresLanguagePreference.selected) }

    @objc(resetLanguage)
    static func resetLanguage() { UserDefaults.standard.removeObject(forKey: AresLanguagePreference.key) }
}
