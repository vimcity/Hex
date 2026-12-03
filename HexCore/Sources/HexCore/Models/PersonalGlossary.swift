import Foundation

public struct PersonalGlossaryEntry: Equatable, Sendable {
    public var term: String
    public var aliases: [String]

    public init(term: String, aliases: [String] = []) {
        self.term = term
        self.aliases = aliases
    }
}

public enum PersonalGlossary {
    public static func parse(_ text: String) -> [PersonalGlossaryEntry] {
        if !text.components(separatedBy: .newlines).contains(where: { $0.hasPrefix("* ") }) {
            return text.components(separatedBy: .newlines).compactMap { line in
                let term = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !term.hasPrefix("#"), (2...64).contains(term.count) else { return nil }
                return PersonalGlossaryEntry(term: term)
            }
        }
        var entries: [PersonalGlossaryEntry] = []
        var term = ""
        var aliases: [String] = []
        var enabled = false
        func appendEntry() {
            if enabled, (2...64).contains(term.count) {
                entries.append(.init(term: term, aliases: aliases))
            }
        }
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("* ") {
                appendEntry()
                term = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                aliases = []
                enabled = false
            } else if line.hasPrefix(":ALIASES:") {
                aliases = line.dropFirst(9).split(separator: "|").prefix(16).map {
                    $0.trimmingCharacters(in: .whitespaces)
                }.filter { (2...64).contains($0.count) }
            } else if line.uppercased() == ":ENABLED: YES" {
                enabled = true
            }
        }
        appendEntry()
        return entries
    }

    public static func load(path: String?, bookmark: Data? = nil) throws -> [PersonalGlossaryEntry] {
        let url: URL
        if let bookmark {
            var stale = false
            url = try URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
            guard !stale else { throw GlossaryError.invalidFile }
        } else {
            guard let path, !path.isEmpty else { return [] }
            url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard ["org", "txt"].contains(url.pathExtension.lowercased()) else { throw GlossaryError.invalidFile }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 524_288 else { throw GlossaryError.invalidFile }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count <= 524_288, let text = String(data: data, encoding: .utf8) else {
            throw GlossaryError.invalidFile
        }
        return parse(text)
    }

    public static func spellings(
        for text: String,
        entries: [PersonalGlossaryEntry],
        dictionary: [WordRemapping],
        limit: Int = 100,
        characterBudget: Int = 1_000
    ) -> [String] {
        let replacementHints = dictionary.filter { rule in
            guard rule.isEnabled, !rule.match.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            let pattern = "(?<!\\w)" + NSRegularExpression.escapedPattern(for: rule.match) + "(?!\\w)"
            return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }.map(\.replacement)
        var result: [String] = []
        var seen: Set<String> = []
        var used = 0
        for term in entries.map(\.term) + replacementHints {
            guard result.count < max(0, limit) else { break }
            guard (2...64).contains(term.count), !term.contains(where: \.isNewline),
                  used + term.count + 1 <= characterBudget,
                  seen.insert(term.lowercased()).inserted else { continue }
            result.append(term)
            used += term.count + 1
        }
        return result
    }

    enum GlossaryError: Error {
        case invalidFile
    }
}
