import AVFoundation
import Foundation
import OSLog

/// Captures microphone audio and yields 20ms PCM chunks suitable for Volc RealtimeAPI:
/// - 16kHz
/// - mono
/// - signed 16-bit little-endian (pcm_s16le)
@MainActor
final class VolcRealtimeMicCapture {
    enum CaptureError: LocalizedError {
        case micPermissionDenied
        case noInput
        case converterInitFailed

        var errorDescription: String? {
            switch self {
            case .micPermissionDenied:
                "麦克风权限被拒绝"
            case .noInput:
                "未检测到可用的音频输入设备"
            case .converterInitFailed:
                "音频重采样器初始化失败"
            }
        }
    }

    private let logger = Logger(subsystem: "bot.molt", category: "volc.mic")

    private var engine: AVAudioEngine?
    private var converter: AVAudioConverter?
    private var outputFormat: AVAudioFormat?

    private var continuation: AsyncStream<Data>.Continuation?
    private var pending = Data()

    private var isRunning = false

    func start() async throws -> AsyncStream<Data> {
        if self.isRunning {
            self.stop()
        }
        self.isRunning = true

        guard await Self.requestMicPermissionIfNeeded() else {
            throw CaptureError.micPermissionDenied
        }

        let engine = AVAudioEngine()
        self.engine = engine

        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.channelCount > 0, inputFormat.sampleRate > 0 else {
            self.engine = nil
            throw CaptureError.noInput
        }

        // Target: 16kHz mono int16 PCM.
        guard let outFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: 16_000,
            channels: 1,
            interleaved: true)
        else {
            self.engine = nil
            throw CaptureError.converterInitFailed
        }
        self.outputFormat = outFormat

        guard let converter = AVAudioConverter(from: inputFormat, to: outFormat) else {
            self.engine = nil
            throw CaptureError.converterInitFailed
        }
        self.converter = converter

        // Use ~20ms buffers at the input sample rate.
        let framesPer20ms = max(128, Int((inputFormat.sampleRate * 0.02).rounded()))
        let bufferSize = AVAudioFrameCount(min(max(framesPer20ms, 256), 4096))

        let stream = AsyncStream<Data> { cont in
            self.continuation = cont
            cont.onTermination = { @Sendable _ in
                Task { @MainActor in self.stop() }
            }
        }

        self.pending.removeAll(keepingCapacity: true)

        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: bufferSize, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            self.handleTapBuffer(buffer)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            self.stop()
            throw error
        }

        self.logger.info(
            "mic capture started input_sr=\(inputFormat.sampleRate, privacy: .public) " +
                "buffer=\(bufferSize, privacy: .public)")
        return stream
    }

    func stop() {
        guard self.isRunning else { return }
        self.isRunning = false

        self.engine?.inputNode.removeTap(onBus: 0)
        self.engine?.stop()
        self.engine = nil
        self.converter = nil
        self.outputFormat = nil

        self.pending.removeAll(keepingCapacity: false)

        self.continuation?.finish()
        self.continuation = nil

        self.logger.info("mic capture stopped")
    }

    // MARK: - Private

    private func handleTapBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let converter, let outFormat = self.outputFormat else { return }

        let ratio = outFormat.sampleRate / buffer.format.sampleRate
        let outCapacity = AVAudioFrameCount(max(1, (Double(buffer.frameLength) * ratio).rounded(.up)))
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: outCapacity) else { return }

        // AVAudioConverterInputBlock is @Sendable under Swift 6; AVAudioPCMBuffer isn't Sendable.
        // We only use it synchronously for this convert() call, so it's safe to wrap as unchecked.
        final class BufferBox: @unchecked Sendable {
            let value: AVAudioPCMBuffer
            init(_ value: AVAudioPCMBuffer) { self.value = value }
        }
        let boxed = BufferBox(buffer)
        let inputBlock: AVAudioConverterInputBlock = { _, outStatus in
            outStatus.pointee = .haveData
            return boxed.value
        }

        var err: NSError?
        let status = converter.convert(to: outBuffer, error: &err, withInputFrom: inputBlock)
        if status == .error || err != nil {
            // Don't kill the whole pipeline for transient converter errors.
            return
        }

        guard outBuffer.frameLength > 0 else { return }
        guard let ptr = outBuffer.int16ChannelData?.pointee else { return }

        let byteCount = Int(outBuffer.frameLength) * MemoryLayout<Int16>.size
        let pcm = Data(bytes: ptr, count: byteCount)
        self.pending.append(pcm)

        // Volc recommends 20ms per packet: 16kHz * 20ms = 320 samples = 640 bytes (int16 mono).
        let chunkSize = 640
        while self.pending.count >= chunkSize {
            let chunk = self.pending.prefix(chunkSize)
            self.pending.removeFirst(chunkSize)
            self.continuation?.yield(Data(chunk))
        }
    }

    private static func requestMicPermissionIfNeeded() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .denied, .restricted:
            return false
        case .notDetermined:
            return await withCheckedContinuation { cont in
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    cont.resume(returning: granted)
                }
            }
        @unknown default:
            return false
        }
    }
}

