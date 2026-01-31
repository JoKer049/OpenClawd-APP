import Foundation

// Minimal encoder/decoder for Volcengine "RealtimeAPI" binary protocol (v1).
// Docs: https://www.volcengine.com/docs/6561/1594356

enum VolcRealtimeProtocol {
    enum MessageType: UInt8, Sendable {
        case fullClientRequest = 0b0001
        case audioOnlyRequest = 0b0010
        case fullServerResponse = 0b1001
        case audioOnlyResponse = 0b1011
        case error = 0b1111
    }

    enum Serialization: UInt8, Sendable {
        case raw = 0b0000
        case json = 0b0001
    }

    enum Compression: UInt8, Sendable {
        case none = 0b0000
        case gzip = 0b0001
    }

    /// Event IDs used by the realtime dialogue API (partial list).
    enum EventID: UInt32, Sendable {
        // Connect
        case startConnection = 1
        case finishConnection = 2

        // Session
        case startSession = 100
        case finishSession = 102

        // Client actions
        case taskRequestAudio = 200
        case chatTextQuery = 501

        // Server events
        case connectionStarted = 50
        case connectionFailed = 51
        case connectionFinished = 52
        case sessionStarted = 150
        case sessionFailed = 153
        case asrResponse = 451
        case ttsResponse = 352
        case chatResponse = 550
        case dialogCommonError = 599
    }

    struct Header: Sendable {
        let version: UInt8
        let headerSizeWords: UInt8 // number of 4-byte words
        let messageType: MessageType
        let flags: UInt8 // right 4 bits
        let serialization: Serialization
        let compression: Compression
    }

    struct Frame: Sendable {
        let header: Header
        let eventID: UInt32?
        let sessionID: String?
        let payload: Data
    }

    // MARK: - Encode

    static func makeFrame(
        messageType: MessageType,
        serialization: Serialization,
        compression: Compression = .none,
        flags: UInt8,
        eventID: UInt32?,
        sessionID: String?,
        payload: Data
    ) throws -> Data {
        let version: UInt8 = 0b0001
        let headerSizeWords: UInt8 = 0b0001 // fixed 4 bytes

        var out = Data()
        out.reserveCapacity(4 + 4 + (sessionID?.utf8.count ?? 0) + 8 + payload.count)

        let b0 = (version << 4) | (headerSizeWords & 0x0F)
        let b1 = (messageType.rawValue << 4) | (flags & 0x0F)
        let b2 = (serialization.rawValue << 4) | (compression.rawValue & 0x0F)
        let b3: UInt8 = 0
        out.append(contentsOf: [b0, b1, b2, b3])

        if (flags & 0b0100) != 0 {
            guard let eventID else {
                throw VolcRealtimeProtocolError.invalidFrame("flags include event but eventID is nil")
            }
            out.appendUInt32BE(eventID)
        } else if eventID != nil {
            // ignore; caller asked for event but didn't set flag
        }

        if let sessionID {
            let bytes = Array(sessionID.utf8)
            out.appendUInt32BE(UInt32(bytes.count))
            out.append(contentsOf: bytes)
        }

        out.appendUInt32BE(UInt32(payload.count))
        out.append(payload)
        return out
    }

    // MARK: - Decode

    static func decodeFrame(_ data: Data) throws -> Frame {
        guard data.count >= 8 else { throw VolcRealtimeProtocolError.invalidFrame("too short") }

        let b0 = data[0]
        let b1 = data[1]
        let b2 = data[2]

        let version = (b0 >> 4) & 0x0F
        let headerSizeWords = b0 & 0x0F
        let headerSizeBytes = Int(headerSizeWords) * 4
        guard version == 0b0001 else { throw VolcRealtimeProtocolError.invalidFrame("unsupported version \(version)") }
        guard headerSizeBytes == 4 else {
            throw VolcRealtimeProtocolError.invalidFrame("unsupported header size \(headerSizeBytes)")
        }

        let messageTypeRaw = (b1 >> 4) & 0x0F
        guard let messageType = MessageType(rawValue: messageTypeRaw) else {
            throw VolcRealtimeProtocolError.invalidFrame("unknown messageType \(messageTypeRaw)")
        }
        let flags = b1 & 0x0F

        let serializationRaw = (b2 >> 4) & 0x0F
        guard let serialization = Serialization(rawValue: serializationRaw) else {
            throw VolcRealtimeProtocolError.invalidFrame("unknown serialization \(serializationRaw)")
        }
        let compressionRaw = b2 & 0x0F
        guard let compression = Compression(rawValue: compressionRaw) else {
            throw VolcRealtimeProtocolError.invalidFrame("unknown compression \(compressionRaw)")
        }

        var idx = headerSizeBytes
        var eventID: UInt32?
        if (flags & 0b0100) != 0 {
            eventID = try data.readUInt32BE(at: &idx)
        }

        // Session ID is not explicitly signaled by flags; the protocol defines it as present for Session-class events.
        // We detect it heuristically so we can safely parse both "has session id" and "no session id" frames.
        var sessionID: String?
        if let eventID, shouldExpectSessionID(eventID: eventID) {
            if let parsed = try data.tryReadSessionID(at: &idx) {
                sessionID = parsed
            }
        }

        let payloadSize = Int(try data.readUInt32BE(at: &idx))
        guard payloadSize >= 0 else { throw VolcRealtimeProtocolError.invalidFrame("negative payload size") }
        guard idx + payloadSize <= data.count else {
            throw VolcRealtimeProtocolError.invalidFrame("payload truncated")
        }
        let payload = data.subdata(in: idx..<(idx + payloadSize))
        return Frame(
            header: Header(
                version: version,
                headerSizeWords: headerSizeWords,
                messageType: messageType,
                flags: flags,
                serialization: serialization,
                compression: compression),
            eventID: eventID,
            sessionID: sessionID,
            payload: payload)
    }

    private static func shouldExpectSessionID(eventID: UInt32) -> Bool {
        // In docs: session id required for Session-level events. Practically, server audio/text events also include it.
        // We treat all IDs >= 100 as "likely session scoped".
        eventID >= 100
    }
}

enum VolcRealtimeProtocolError: LocalizedError, Sendable {
    case invalidFrame(String)

    var errorDescription: String? {
        switch self {
        case let .invalidFrame(msg):
            "Volc realtime protocol error: \(msg)"
        }
    }
}

private extension Data {
    mutating func appendUInt32BE(_ value: UInt32) {
        self.append(UInt8((value >> 24) & 0xFF))
        self.append(UInt8((value >> 16) & 0xFF))
        self.append(UInt8((value >> 8) & 0xFF))
        self.append(UInt8(value & 0xFF))
    }

    func readUInt32BE(at idx: inout Int) throws -> UInt32 {
        guard idx + 4 <= self.count else { throw VolcRealtimeProtocolError.invalidFrame("unexpected EOF") }
        let b0 = UInt32(self[idx]); idx += 1
        let b1 = UInt32(self[idx]); idx += 1
        let b2 = UInt32(self[idx]); idx += 1
        let b3 = UInt32(self[idx]); idx += 1
        return (b0 << 24) | (b1 << 16) | (b2 << 8) | b3
    }

    func tryReadSessionID(at idx: inout Int) throws -> String? {
        let originalIdx = idx
        guard idx + 4 <= self.count else { return nil }

        let len = Int(try self.readUInt32BE(at: &idx))
        guard len > 0, len <= 256 else {
            idx = originalIdx
            return nil
        }
        guard idx + len <= self.count else {
            idx = originalIdx
            return nil
        }
        let bytes = self[idx..<(idx + len)]
        idx += len

        guard let str = String(data: bytes, encoding: .utf8) else {
            idx = originalIdx
            return nil
        }
        let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            idx = originalIdx
            return nil
        }
        // Very loose validation: UUID-like or token-like.
        guard trimmed.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else {
            idx = originalIdx
            return nil
        }
        return trimmed
    }
}

