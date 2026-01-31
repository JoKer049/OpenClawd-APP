import Foundation
import OSLog

/// A minimal Speech-to-Speech "call" client for Volcengine Doubao RealtimeAPI (WebSocket + binary protocol).
///
/// - Docs: https://www.volcengine.com/docs/6561/1594356
/// - WebSocket: wss://openspeech.bytedance.com/api/v3/realtime/dialogue
actor VolcRealtimeCall {
    struct Config: Sendable {
        var appId: String
        var accessKey: String

        /// StartSession: dialog.extra.model. Examples: "O", "SC", "1.2.1.0", "2.2.0.0".
        var model: String = "O"

        /// StartSession: tts.speaker. For O/O2.0, try:
        /// - zh_female_vv_jupiter_bigtts (default "vv")
        /// - zh_female_xiaohe_jupiter_bigtts
        /// - zh_male_yunzhou_jupiter_bigtts
        /// - zh_male_xiaotian_jupiter_bigtts
        var speaker: String = "zh_female_vv_jupiter_bigtts"

        /// Ask server to return PCM (so we don't need to decode opus).
        var ttsOutputFormat: String = "pcm_s16le"
        var ttsOutputSampleRate: Int = 24_000

        /// Microphone upload format (recommended by docs).
        var asrInputFormat: String = "pcm"
        var asrInputSampleRate: Int = 16_000
        var asrInputChannels: Int = 1
    }

    enum Update: Sendable {
        case log(String)
        case sessionStarted(dialogId: String?)
        case asr(text: String, isInterim: Bool)
        case reply(text: String)
        case error(String)
    }

    private let logger = Logger(subsystem: "bot.molt", category: "volc.realtime")
    private let url = URL(string: "wss://openspeech.bytedance.com/api/v3/realtime/dialogue")!

    private var ws: URLSessionWebSocketTask?
    private var connectId: String?
    private var sessionId: String?

    private var updatesCont: AsyncStream<Update>.Continuation?
    private var audioCont: AsyncThrowingStream<Data, Error>.Continuation?
    private var recvTask: Task<Void, Never>?
    private var started = false

    func start(config: Config) async throws -> (updates: AsyncStream<Update>, pcmAudio: AsyncThrowingStream<Data, Error>) {
        if self.started {
            await self.stop()
        }
        self.started = true

        let updates = AsyncStream<Update> { cont in
            cont.onTermination = { @Sendable _ in
                Task { await self.stop() }
            }
            // This initializer runs synchronously; safe to store directly without an extra Task hop.
            self.updatesCont = cont
        }

        let audio = AsyncThrowingStream<Data, Error> { cont in
            self.audioCont = cont
        }

        try await self.connect(config: config)
        return (updates: updates, pcmAudio: audio)
    }

    func stop() async {
        self.started = false
        self.recvTask?.cancel()
        self.recvTask = nil

        // Best-effort protocol shutdown (ignore errors).
        if let ws, let sessionId {
            try? await self.sendEvent(
                ws: ws,
                messageType: .fullClientRequest,
                event: .finishSession,
                sessionId: sessionId,
                json: [:])
        }
        if let ws {
            try? await self.sendEvent(
                ws: ws,
                messageType: .fullClientRequest,
                event: .finishConnection,
                sessionId: nil,
                json: [:])
        }

        self.ws?.cancel(with: .goingAway, reason: nil)
        self.ws = nil
        self.connectId = nil
        self.sessionId = nil

        self.updatesCont?.finish()
        self.updatesCont = nil

        self.audioCont?.finish()
        self.audioCont = nil
    }

    func sendAudioFrame(_ pcm16kS16leMono: Data) async {
        guard let ws, let sessionId else { return }
        do {
            let frame = try VolcRealtimeProtocol.makeFrame(
                messageType: .audioOnlyRequest,
                serialization: .raw,
                flags: 0b0100, // event
                eventID: VolcRealtimeProtocol.EventID.taskRequestAudio.rawValue,
                sessionID: sessionId,
                payload: pcm16kS16leMono)
            try await ws.send(.data(frame))
        } catch {
            self.yield(.error("send audio failed: \(error.localizedDescription)"))
        }
    }

    func sendText(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let ws, let sessionId else { return }
        do {
            try await self.sendEvent(
                ws: ws,
                messageType: .fullClientRequest,
                event: .chatTextQuery,
                sessionId: sessionId,
                json: [
                    "content": trimmed,
                ])
        } catch {
            self.yield(.error("send text failed: \(error.localizedDescription)"))
        }
    }

    // MARK: - Private

    private func yield(_ update: Update) {
        self.updatesCont?.yield(update)
    }

    private func connect(config: Config) async throws {
        let connectId = UUID().uuidString
        let sessionId = UUID().uuidString
        self.connectId = connectId
        self.sessionId = sessionId

        var req = URLRequest(url: self.url)
        req.timeoutInterval = 20
        req.setValue(config.appId, forHTTPHeaderField: "X-Api-App-ID")
        req.setValue(config.accessKey, forHTTPHeaderField: "X-Api-Access-Key")
        req.setValue("volc.speech.dialog", forHTTPHeaderField: "X-Api-Resource-Id")
        req.setValue("PlgvMymc7f3tQnJ6", forHTTPHeaderField: "X-Api-App-Key")
        req.setValue(connectId, forHTTPHeaderField: "X-Api-Connect-Id")

        let task = URLSession.shared.webSocketTask(with: req)
        self.ws = task
        task.resume()
        self.yield(.log("websocket connected (connect_id=\(connectId))"))

        // Connect phase
        try await self.sendEvent(
            ws: task,
            messageType: .fullClientRequest,
            event: .startConnection,
            sessionId: nil,
            json: [:])

        // Session phase
        try await self.sendEvent(
            ws: task,
            messageType: .fullClientRequest,
            event: .startSession,
            sessionId: sessionId,
            json: self.startSessionJSON(config: config))

        self.recvTask?.cancel()
        self.recvTask = Task { [weak self] in
            guard let self else { return }
            await self.receiveLoop()
        }
    }

    private func sendEvent(
        ws: URLSessionWebSocketTask,
        messageType: VolcRealtimeProtocol.MessageType,
        event: VolcRealtimeProtocol.EventID,
        sessionId: String?,
        json: [String: Any]
    ) async throws {
        let payload = try JSONSerialization.data(withJSONObject: json, options: [])
        let frame = try VolcRealtimeProtocol.makeFrame(
            messageType: messageType,
            serialization: .json,
            flags: 0b0100, // event
            eventID: event.rawValue,
            sessionID: sessionId,
            payload: payload)
        try await ws.send(.data(frame))
    }

    private func startSessionJSON(config: Config) -> [String: Any] {
        // Keep this minimal: request PCM output so playback is straightforward.
        return [
            "asr": [
                "audio_info": [
                    "format": config.asrInputFormat,
                    "sample_rate": config.asrInputSampleRate,
                    "channel": config.asrInputChannels,
                ],
            ],
            "tts": [
                "speaker": config.speaker,
                "audio_config": [
                    "channel": 1,
                    "format": config.ttsOutputFormat,
                    "sample_rate": config.ttsOutputSampleRate,
                ],
            ],
            "dialog": [
                "bot_name": "豆包",
                "extra": [
                    "model": config.model,
                ],
            ],
        ]
    }

    private func receiveLoop() async {
        guard let ws else { return }
        while !Task.isCancelled {
            do {
                let msg = try await ws.receive()
                switch msg {
                case let .data(data):
                    try await self.handleIncomingFrame(data)
                case let .string(str):
                    self.yield(.log("ws string: \(str)"))
                @unknown default:
                    self.yield(.log("ws unknown message"))
                }
            } catch {
                if Task.isCancelled { return }
                self.logger.error("ws receive failed: \(error.localizedDescription, privacy: .public)")
                self.yield(.error("ws receive failed: \(error.localizedDescription)"))
                self.audioCont?.finish(throwing: error)
                await self.stop()
                return
            }
        }
    }

    private func handleIncomingFrame(_ data: Data) async throws {
        let frame = try VolcRealtimeProtocol.decodeFrame(data)

        if frame.header.messageType == .error {
            let msg = String(data: frame.payload, encoding: .utf8) ?? "(binary error payload)"
            self.yield(.error("server error frame: \(msg)"))
            return
        }

        guard let eventID = frame.eventID else {
            self.yield(.log("frame without event id type=\(frame.header.messageType.rawValue) bytes=\(frame.payload.count)"))
            return
        }

        switch VolcRealtimeProtocol.EventID(rawValue: eventID) {
        case .connectionStarted:
            self.yield(.log("connection started"))
        case .connectionFailed:
            let msg = try self.decodeErrorMessage(frame.payload) ?? "connection failed"
            self.yield(.error(msg))
        case .sessionStarted:
            let dialogId = try self.decodeDialogId(frame.payload)
            self.yield(.sessionStarted(dialogId: dialogId))
        case .sessionFailed:
            let msg = try self.decodeErrorMessage(frame.payload) ?? "session failed"
            self.yield(.error(msg))
        case .asrResponse:
            if let update = try self.decodeASR(frame.payload) {
                self.yield(update)
            }
        case .chatResponse:
            if let text = try self.decodeChat(frame.payload) {
                self.yield(.reply(text: text))
            }
        case .ttsResponse:
            // Audio bytes (PCM if requested in StartSession).
            self.audioCont?.yield(frame.payload)
        case .dialogCommonError:
            let msg = try self.decodeErrorMessage(frame.payload) ?? "dialog error"
            self.yield(.error(msg))
        default:
            // Ignore other events for the minimal call feature.
            break
        }
    }

    private func decodeDialogId(_ payload: Data) throws -> String? {
        struct SessionStarted: Decodable { let dialog_id: String? }
        guard !payload.isEmpty else { return nil }
        do {
            return try JSONDecoder().decode(SessionStarted.self, from: payload).dialog_id
        } catch {
            self.logger.debug("sessionStarted decode failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private func decodeErrorMessage(_ payload: Data) throws -> String? {
        struct Err: Decodable {
            let error: String?
            let message: String?
            let status_code: String?
        }
        guard !payload.isEmpty else { return nil }
        if let decoded = try? JSONDecoder().decode(Err.self, from: payload) {
            if let e = decoded.error, !e.isEmpty { return e }
            if let m = decoded.message, !m.isEmpty { return m }
            if let s = decoded.status_code, !s.isEmpty { return "status_code=\(s)" }
        }
        return String(data: payload, encoding: .utf8)
    }

    private func decodeASR(_ payload: Data) throws -> Update? {
        struct ASR: Decodable {
            struct Result: Decodable {
                let text: String?
                let is_interim: Bool?
            }
            let results: [Result]?
        }
        guard !payload.isEmpty else { return nil }
        guard let decoded = try? JSONDecoder().decode(ASR.self, from: payload) else { return nil }
        guard let first = decoded.results?.first, let text = first.text else { return nil }
        return .asr(text: text, isInterim: first.is_interim ?? false)
    }

    private func decodeChat(_ payload: Data) throws -> String? {
        struct Chat: Decodable { let content: String? }
        guard !payload.isEmpty else { return nil }
        return (try? JSONDecoder().decode(Chat.self, from: payload).content)
    }
}

