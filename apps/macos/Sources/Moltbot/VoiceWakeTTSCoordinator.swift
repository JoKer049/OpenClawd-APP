import Foundation
import MoltbotChatUI
import MoltbotKit
import MoltbotProtocol
import OSLog

private let logger = Logger(subsystem: "bot.molt", category: "voicewake.tts")

/// Coordinates Voice Wake replies: registers runIds from forwarded invocations and plays TTS when
/// the corresponding chat final event is received from the gateway.
actor VoiceWakeTTSCoordinator {
    static let shared = VoiceWakeTTSCoordinator()

    /// runId -> sessionKey for runs we should play TTS on when chat final arrives.
    private var pending: [String: String] = [:]
    private var subscriptionTask: Task<Void, Never>?

    private init() {}

    /// Register a Voice Wake run so we play TTS when its chat final is received.
    func register(runId: String, sessionKey: String) {
        guard !runId.isEmpty else { return }
        pending[runId] = sessionKey
        startSubscriptionIfNeeded()
    }

    private func unregister(runId: String) {
        pending.removeValue(forKey: runId)
    }

    private func startSubscriptionIfNeeded() {
        guard subscriptionTask == nil else { return }
        subscriptionTask = Task { [weak self] in
            guard let self else { return }
            let stream = await GatewayConnection.shared.subscribe()
            for await push in stream {
                if Task.isCancelled { return }
                await self.handle(push: push)
            }
        }
    }

    private func handle(push: GatewayPush) {
        guard case let .event(evt) = push, evt.event == "chat" else { return }
        guard let payload = evt.payload,
              let data = try? JSONEncoder().encode(payload),
              let chat = try? JSONDecoder().decode(MoltbotChatEventPayload.self, from: data)
        else { return }
        guard chat.state == "final",
              let runId = chat.runId,
              let sessionKey = chat.sessionKey,
              pending[runId] == sessionKey
        else { return }
        unregister(runId: runId)
        guard let text = Self.assistantText(from: chat), !text.isEmpty else { return }
        Task {
            await TalkModeRuntime.shared.playAssistantTextForVoiceWake(text)
            logger.info("voice wake TTS played runId=\(runId, privacy: .public)")
        }
    }

    /// Extract assistant text from chat final message (role assistant, content array with type text).
    private static func assistantText(from chat: MoltbotChatEventPayload) -> String? {
        guard let messageAny = chat.message else { return nil }
        guard let data = try? JSONEncoder().encode(messageAny) else { return nil }
        guard let message = try? JSONDecoder().decode(MoltbotChatMessage.self, from: data) else {
            return nil
        }
        let text = message.content.compactMap(\.text).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
