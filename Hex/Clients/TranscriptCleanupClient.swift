import ComposableArchitecture
import Foundation
import HexCore
import Security

@DependencyClient
struct TranscriptCleanupClient {
    var clean: @Sendable (String, TranscriptCleanupSettings, [WordRemapping]) async throws -> String
}

extension TranscriptCleanupClient: DependencyKey {
    static let liveValue = Self(clean: { text, settings, dictionary in
        let glossary: [PersonalGlossaryEntry]
        do {
            glossary = try PersonalGlossary.load(path: settings.glossaryPath, bookmark: settings.glossaryBookmark)
        } catch {
            HexLog.transcription.warning("Personal glossary unavailable; continuing without glossary hints")
            glossary = []
        }
        let request = try TranscriptCleanup.request(
            text: text, settings: settings, dictionary: dictionary,
            apiKey: try CleanupCredential.read(), glossary: glossary
        )
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 15
        let session = URLSession(configuration: configuration, delegate: LoopbackOnlyRedirectDelegate(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        return try TranscriptCleanup.response(data: data, statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0, originalText: text)
    })
    static let testValue = Self(clean: { text, _, _ in text })
}

extension DependencyValues {
    var transcriptCleanup: TranscriptCleanupClient {
        get { self[TranscriptCleanupClient.self] }
        set { self[TranscriptCleanupClient.self] = newValue }
    }
}

private final class LoopbackOnlyRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

enum CleanupCredential {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "Hex") + ".cleanup",
         kSecAttrAccount as String: "api-key"]
    }

    static func read() throws -> String {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = result as? Data else { throw CredentialError(status: status) }
        return String(decoding: data, as: UTF8.self)
    }

    static func save(_ value: String) throws {
        let attributes = [kSecValueData as String: Data(value.utf8)]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var item = query.merging(attributes) { _, new in new }
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let added = SecItemAdd(item as CFDictionary, nil)
            guard added == errSecSuccess else { throw CredentialError(status: added) }
        } else if status != errSecSuccess {
            throw CredentialError(status: status)
        }
    }

    struct CredentialError: LocalizedError {
        let status: OSStatus
        var errorDescription: String? { "Keychain access failed (\(status))." }
    }
}
