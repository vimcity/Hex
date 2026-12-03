import ComposableArchitecture
import Dependencies
import DependenciesMacros
import Foundation
import HexCore

private let voiceWorkbenchLogger = HexLog.transcription

@DependencyClient
struct VoiceWorkbenchClient {
  var submitTranscript: @Sendable (String) async -> Void = { _ in }
}

extension VoiceWorkbenchClient: DependencyKey {
  static var liveValue: Self {
    Self(
      submitTranscript: { transcript in
        guard let command = ProcessInfo.processInfo.environment["HEX_POST_TRANSCRIPT_COMMAND"],
              !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
          return
        }

        await VoiceWorkbenchCommandRunner.run(command: command, transcript: transcript)
      }
    )
  }
}

extension DependencyValues {
  var voiceWorkbench: VoiceWorkbenchClient {
    get { self[VoiceWorkbenchClient.self] }
    set { self[VoiceWorkbenchClient.self] = newValue }
  }
}

enum VoiceWorkbenchCommandRunner {
  static func run(command: String, transcript: String) async {
    await Task.detached(priority: .utility) {
      let process = Process()
      process.executableURL = URL(fileURLWithPath: "/bin/zsh")
      process.arguments = ["-lc", command]

      let stdin = Pipe()
      process.standardInput = stdin
      process.standardOutput = FileHandle.nullDevice
      process.standardError = FileHandle.nullDevice

      do {
        try process.run()
        if let data = transcript.data(using: .utf8) {
          stdin.fileHandleForWriting.write(data)
        }
        stdin.fileHandleForWriting.closeFile()
        voiceWorkbenchLogger.info("Submitted transcript to HEX_POST_TRANSCRIPT_COMMAND")
      } catch {
        voiceWorkbenchLogger.error("Failed to submit transcript to HEX_POST_TRANSCRIPT_COMMAND: \(error.localizedDescription, privacy: .public)")
      }
    }.value
  }
}
