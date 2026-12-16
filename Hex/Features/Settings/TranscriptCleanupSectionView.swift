import ComposableArchitecture
import HexCore
import SwiftUI
import UniformTypeIdentifiers

struct TranscriptCleanupSectionView: View {
    @Bindable var store: StoreOf<SettingsFeature>
    @State private var apiKey = ""
    @State private var credentialStatus = ""
    @State private var selectingGlossary = false
    @State private var glossaryStatus = ""
    @State private var testStatus = ""
    @State private var testingConnection = false
    @Dependency(\.transcriptCleanup) private var cleanup

    var body: some View {
        Section("Local AI cleanup") {
            Toggle("Clean up dictation before pasting", isOn: setting(\.isEnabled))
            Text("Uses a running local OpenAI-compatible server after transcription. Adds latency; failures keep your original text. Hex does not download or start the cleanup model.")
                .settingsCaption()
            Stepper(value: setting(\.minimumWordsForCleanup), in: 0...50) {
                Text("Skip AI cleanup for dictations under \(store.hexSettings.transcriptCleanup.minimumWordsForCleanup) words")
            }
            Text("Shorter dictations paste as-is without the AI step. Set to 0 to always clean up. Short utterances have little to clean and are where the model most often replies instead of editing.")
                .settingsCaption()
            TextField("Local server base URL (e.g. http://127.0.0.1:1234/v1)", text: setting(\.baseURL))
            TextField("Served model ID", text: setting(\.model))
            Toggle("Send non-thinking options", isOn: setting(\.useNonThinkingOptions))
            Text("Optional compatibility settings; disable if your server does not accept them.").settingsCaption()
            SecureField("Server API key (stored in Keychain)", text: $apiKey)
            Button("Save API key") {
                do {
                    try CleanupCredential.save(apiKey)
                    apiKey = ""
                    credentialStatus = "API key saved."
                } catch {
                    credentialStatus = error.localizedDescription
                }
            }
            if !credentialStatus.isEmpty { Text(credentialStatus).settingsCaption() }
            Button(testingConnection ? "Testing…" : "Test cleanup connection") {
                testingConnection = true
                testStatus = ""
                let settings = store.hexSettings.transcriptCleanup
                Task {
                    do {
                        let output = try await cleanup.clean("Um hello there.", settings, [])
                        testStatus = "Connected. Sample result: \(output)"
                    } catch {
                        testStatus = "Cleanup failed: \(error.localizedDescription)"
                    }
                    testingConnection = false
                }
            }
            .disabled(testingConnection)
            if !testStatus.isEmpty { Text(testStatus).settingsCaption() }
            Text("Only loopback HTTP endpoints are allowed. Enter the server base URL and model ID configured in your local runner.")
                .settingsCaption()
            LabeledContent("Hex Dictionary", value: store.hexSettings.transcriptCleanup.glossaryPath ?? "None selected")
            HStack {
                Button("Choose dictionary file…") { selectingGlossary = true }
                if store.hexSettings.transcriptCleanup.glossaryPath != nil {
                    Button("Clear dictionary") {
                        var settings = store.hexSettings.transcriptCleanup
                        settings.glossaryPath = nil
                        settings.glossaryBookmark = nil
                        store.send(.setTranscriptCleanup(settings))
                    }
                }
            }
            if !glossaryStatus.isEmpty { Text(glossaryStatus).settingsCaption() }
            Text("Choose a .txt file with one term per line, or an existing Org glossary. Up to 100 terms / 1,000 characters are sent as spelling hints with each cleanup.")
                .settingsCaption()
            Text("Style guide")
            TextEditor(text: setting(\.stylePrompt))
                .font(.body)
                .frame(minHeight: 100)
            Button("Use tested cleanup style") {
                var settings = store.hexSettings.transcriptCleanup
                settings.stylePrompt = TranscriptCleanupSettings.defaultStylePrompt
                store.send(.setTranscriptCleanup(settings))
            }
            Text("Dictionary: add heard → preferred spelling under Word rules → Replacements. Rules run once before cleanup; preferred spellings are included in the prompt. Preview shows rules only, not AI cleanup.")
                .settingsCaption()
        }
        .onAppear { refreshGlossaryStatus() }
        .fileImporter(isPresented: $selectingGlossary, allowedContentTypes: [.data]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let entries = try PersonalGlossary.load(path: url.path)
                let bookmark = try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                                                    includingResourceValuesForKeys: nil, relativeTo: nil)
                var settings = store.hexSettings.transcriptCleanup
                settings.glossaryPath = url.path
                settings.glossaryBookmark = bookmark
                store.send(.setTranscriptCleanup(settings))
                glossaryStatus = "Selected dictionary with \(entries.count) entries."
            } catch {
                glossaryStatus = "Could not load dictionary. Select a readable UTF-8 .txt or .org file (up to 512 KB)."
            }
        }
    }

    private func refreshGlossaryStatus() {
        let settings = store.hexSettings.transcriptCleanup
        guard settings.glossaryPath != nil || settings.glossaryBookmark != nil else {
            glossaryStatus = ""
            return
        }
        do {
            let entries = try PersonalGlossary.load(path: settings.glossaryPath, bookmark: settings.glossaryBookmark)
            glossaryStatus = "Dictionary loaded: \(entries.count) terms."
        } catch {
            glossaryStatus = "Dictionary could not be loaded. Choose the file again to re-grant access."
        }
    }

    private func setting<Value>(_ keyPath: WritableKeyPath<TranscriptCleanupSettings, Value>) -> Binding<Value> {
        Binding(
            get: { store.hexSettings.transcriptCleanup[keyPath: keyPath] },
            set: { value in
                var settings = store.hexSettings.transcriptCleanup
                settings[keyPath: keyPath] = value
                store.send(.setTranscriptCleanup(settings))
            }
        )
    }
}
