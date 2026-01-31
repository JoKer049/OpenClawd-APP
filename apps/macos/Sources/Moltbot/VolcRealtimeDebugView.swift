import MoltbotKit
import Observation
import SwiftUI

/// Debug UI for Volcengine Doubao "RealtimeAPI" (speech-to-speech).
///
/// Configure via environment variables (so we don't store secrets in app state yet):
/// - VOLC_REALTIME_APP_ID
/// - VOLC_REALTIME_ACCESS_KEY
/// Optional:
/// - VOLC_REALTIME_MODEL (default: O)
/// - VOLC_REALTIME_SPEAKER (default: zh_female_vv_jupiter_bigtts)
struct VolcRealtimeDebugView: View {
    @State private var model = VolcRealtimeDebugModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Doubao Realtime Voice（Volc RealtimeAPI）")
                        .font(.callout.weight(.semibold))
                    Text("通过麦克风实时上传 16k PCM，服务端返回 PCM 音频并播放。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(self.model.isRunning ? "停止" : "开始") {
                    if self.model.isRunning {
                        self.model.stop()
                    } else {
                        self.model.start()
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            if let error = self.model.errorText {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("Model")
                        .frame(width: 80, alignment: .leading)
                    Text(self.model.configSummary.model)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                }
                HStack(spacing: 10) {
                    Text("Speaker")
                        .frame(width: 80, alignment: .leading)
                    Text(self.model.configSummary.speaker)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                }
                HStack(spacing: 10) {
                    Text("App ID")
                        .frame(width: 80, alignment: .leading)
                    Text(self.model.configSummary.appIdMasked)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                }
            }
            .padding(8)
            .background(Color.secondary.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 6) {
                Text("ASR（服务端识别）")
                    .font(.caption.weight(.semibold))
                Text(self.model.asrText.isEmpty ? "—" : self.model.asrText)
                    .font(.caption)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("回复文本（服务端）")
                    .font(.caption.weight(.semibold))
                Text(self.model.replyText.isEmpty ? "—" : self.model.replyText)
                    .font(.caption)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()

            HStack(spacing: 8) {
                TextField("也可以直接发文本（ChatTextQuery）", text: self.$model.textToSend)
                    .textFieldStyle(.roundedBorder)
                Button("发送") { self.model.sendText() }
                    .buttonStyle(.bordered)
                    .disabled(self.model.textToSend.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("日志")
                    .font(.caption.weight(.semibold))
                ScrollView(.vertical) {
                    Text(self.model.logs.isEmpty ? "—" : self.model.logs)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
                .frame(maxHeight: 140)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }
}

@MainActor
@Observable
final class VolcRealtimeDebugModel {
    struct ConfigSummary: Sendable {
        var model: String = "O"
        var speaker: String = "zh_female_vv_jupiter_bigtts"
        var appIdMasked: String = "未配置"
    }

    var isRunning: Bool = false
    var asrText: String = ""
    var replyText: String = ""
    var logs: String = ""
    var errorText: String?
    var textToSend: String = ""
    var configSummary = ConfigSummary()

    private var call: VolcRealtimeCall?
    private let mic = VolcRealtimeMicCapture()

    private var updatesTask: Task<Void, Never>?
    private var micTask: Task<Void, Never>?
    private var playbackTask: Task<Void, Never>?

    func start() {
        self.errorText = nil
        self.asrText = ""
        self.replyText = ""
        self.appendLog("starting…")

        let env = ProcessInfo.processInfo.environment
        let appId = (env["VOLC_REALTIME_APP_ID"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let accessKey = (env["VOLC_REALTIME_ACCESS_KEY"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let model = (env["VOLC_REALTIME_MODEL"] ?? "O").trimmingCharacters(in: .whitespacesAndNewlines)
        let speaker = (env["VOLC_REALTIME_SPEAKER"] ?? "zh_female_vv_jupiter_bigtts")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        self.configSummary = ConfigSummary(
            model: model.isEmpty ? "O" : model,
            speaker: speaker.isEmpty ? "zh_female_vv_jupiter_bigtts" : speaker,
            appIdMasked: Self.mask(appId))

        guard !appId.isEmpty, !accessKey.isEmpty else {
            self.errorText =
                "缺少环境变量：VOLC_REALTIME_APP_ID / VOLC_REALTIME_ACCESS_KEY（在启动 mac app 的环境里设置）"
            self.appendLog("missing env vars")
            return
        }

        self.isRunning = true

        let call = VolcRealtimeCall()
        self.call = call

        let cfg = VolcRealtimeCall.Config(
            appId: appId,
            accessKey: accessKey,
            model: self.configSummary.model,
            speaker: self.configSummary.speaker)

        self.updatesTask?.cancel()
        self.micTask?.cancel()
        self.playbackTask?.cancel()

        self.updatesTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (updates, audio) = try await call.start(config: cfg)

                // Start audio playback (PCM 24k s16le) immediately.
                self.playbackTask = Task { @MainActor in
                    _ = await PCMStreamingAudioPlayer.shared.play(
                        stream: audio,
                        sampleRate: Double(cfg.ttsOutputSampleRate))
                }

                // Start mic capture + upload.
                self.micTask = Task { [weak self] in
                    guard let self else { return }
                    do {
                        let frames = try await self.mic.start()
                        for await chunk in frames {
                            await call.sendAudioFrame(chunk)
                        }
                    } catch {
                        await MainActor.run {
                            self.appendLog("mic error: \(error.localizedDescription)")
                            self.errorText = error.localizedDescription
                            self.stop()
                        }
                    }
                }

                for await u in updates {
                    self.handleUpdate(u)
                }
            } catch {
                self.appendLog("start failed: \(error.localizedDescription)")
                self.errorText = error.localizedDescription
                self.stop()
            }
        }
    }

    func stop() {
        guard self.isRunning else { return }
        self.isRunning = false

        self.updatesTask?.cancel(); self.updatesTask = nil
        self.micTask?.cancel(); self.micTask = nil
        self.playbackTask?.cancel(); self.playbackTask = nil

        self.mic.stop()
        _ = PCMStreamingAudioPlayer.shared.stop()

        let call = self.call
        self.call = nil
        Task { await call?.stop() }

        self.appendLog("stopped")
    }

    func sendText() {
        let trimmed = self.textToSend.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        self.textToSend = ""
        self.appendLog("send text: \(trimmed)")
        Task { await self.call?.sendText(trimmed) }
    }

    private func handleUpdate(_ update: VolcRealtimeCall.Update) {
        switch update {
        case let .log(msg):
            self.appendLog(msg)
        case let .sessionStarted(dialogId):
            self.appendLog("session started dialog_id=\(dialogId ?? "nil")")
        case let .asr(text, isInterim):
            self.asrText = text + (isInterim ? " …" : "")
        case let .reply(text):
            self.replyText = text
        case let .error(msg):
            self.appendLog("error: \(msg)")
        }
    }

    private func appendLog(_ line: String) {
        let ts = Self.timeString()
        if self.logs.isEmpty {
            self.logs = "[\(ts)] \(line)"
        } else {
            self.logs += "\n[\(ts)] \(line)"
        }
    }

    private static func timeString() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: Date())
    }

    private static func mask(_ value: String) -> String {
        let t = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count >= 6 else { return t.isEmpty ? "未配置" : t }
        let head = t.prefix(3)
        let tail = t.suffix(3)
        return "\(head)…\(tail)"
    }
}

