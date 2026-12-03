import Foundation

@main
struct CleanupRequestTool {
    struct Input: Decodable {
        var text: String
        var glossaryPath: String?
        var output: String?
    }

    static func main() throws {
        let input = try JSONDecoder().decode(Input.self, from: FileHandle.standardInput.readDataToEndOfFile())
        if let output = input.output {
            let valid: Bool
            do {
                try TranscriptCleanup.validate(output, originalText: input.text)
                valid = true
            } catch {
                valid = false
            }
            FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: ["valid": valid]))
        } else {
            let glossary = try PersonalGlossary.load(path: input.glossaryPath)
            var settings = TranscriptCleanupSettings()
            settings.baseURL = "http://127.0.0.1:8001/v1"
            settings.model = "local-splash"
            settings.useNonThinkingOptions = true
            let request = try TranscriptCleanup.request(
                text: input.text, settings: settings, dictionary: [], apiKey: "", glossary: glossary
            )
            if let body = request.httpBody { FileHandle.standardOutput.write(body) }
        }
    }
}
