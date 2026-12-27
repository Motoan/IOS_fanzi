import Foundation

/// BLE 帧封装 / 解析
/// 帧结构：[0x5A][lenLo][lenHi][flags][seq] + payload + [crcHi][crcLo]
/// len = payload.count + 2（含 CRC）
/// flags: bit0 分片续片 / bit1 分片首片 / bit2 响应 / bit3 异步 / bit4 请求
/// 来源：Android 端 d/b.java（Parser）
enum BleFrame {

    struct Request {
        var messageId: UInt8
        var commandId: UInt8
        var payload: [UInt8] = []
        var isEncrypted: Bool = false
        var isRequest: Bool = true
        var isAsync: Bool = false
        var iv: [UInt8] = []
        var key: [UInt8] = []
    }

    struct Response {
        var messageId: UInt8
        var commandId: UInt8
        var payload: [UInt8]
        var checksumValid: Bool
        var isEncrypted: Bool
    }

    // MARK: - 封装

    /// 把一个逻辑请求切成若干 BLE 帧（含分包与 CRC）
    static func buildFrames(_ req: Request) throws -> [[UInt8]] {
        var body: [UInt8] = [req.messageId, req.commandId] + req.payload
        if req.isEncrypted {
            body = try AES128CBC.encrypt(body, iv: req.iv, key: req.key)
        }

        var baseFlags: UInt8 = 0
        if req.isRequest { baseFlags |= BleConstants.flagRequest }
        if req.isAsync { baseFlags |= BleConstants.flagAsync }

        let chunk = BleConstants.chunkSize
        if body.count <= chunk {
            return [singleFrame(body, flags: baseFlags, seq: 0, headerTag: BleConstants.label5A)]
        }

        var frames: [[UInt8]] = []
        let total = body.count
        var index = 0
        var offset = 0
        while offset < total {
            let end = min(offset + chunk, total)
            let slice = Array(body[offset..<end])
            var flags = baseFlags
            if index == 0 {
                flags |= 0x02                       // 首片
            } else if end == total {
                flags |= 0x03                       // 末片
            } else {
                flags |= 0x01                       // 续片
            }
            frames.append(singleFrame(slice, flags: flags, seq: UInt8(index), headerTag: BleConstants.label5A))
            offset = end
            index += 1
        }
        return frames
    }

    private static func singleFrame(_ payload: [UInt8],
                                    flags: UInt8,
                                    seq: UInt8,
                                    headerTag: UInt8) -> [UInt8] {
        let len = payload.count + BleConstants.checksumLength
        let header: [UInt8] = [headerTag, UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF), flags, seq]
        var frame = header + payload
        let crc = CRC16.ccittFalseBytes(frame)
        frame.append(contentsOf: crc)
        return frame
    }

    // MARK: - 解析

    /// 分片累积器：把多条通知拼回完整响应
    final class Assembler {
        private var buffer: [UInt8] = []
        private var collecting = false

        func reset() {
            buffer.removeAll()
            collecting = false
        }

        /// 返回 nil 表示还需要更多分片
        func feed(_ frame: [UInt8], iv: [UInt8], key: [UInt8]) throws -> Response? {
            guard frame.count > BleConstants.headerLength + 1, frame[0] == BleConstants.label5A else {
                return nil
            }
            let len = (Int(frame[1]) << 8) | Int(frame[2])
            guard len + BleConstants.headerLength == frame.count else { return nil }

            let flags = frame[3]
            let isFragmented = (flags & 0x01) != 0
            let isFirst = (flags & 0x02) != 0
            let isEncrypted = (flags & 0x03) == 0x03 || (flags & 0x02) != 0

            let bodyEnd = frame.count - BleConstants.checksumLength
            let body = Array(frame[BleConstants.headerLength..<bodyEnd])
            let crcOK = CRC16.ccittFalse(Array(frame[0..<bodyEnd]))
                == (UInt16(frame[frame.count - 2]) << 8 | UInt16(frame[frame.count - 1]))

            // 单包
            if !isFragmented && (flags & 0x02) == 0 {
                var plain = body
                if (flags & 0x08) != 0 && !iv.isEmpty && !key.isEmpty {
                    plain = try AES128CBC.decrypt(body, iv: iv, key: key)
                }
                guard plain.count >= 2 else { return nil }
                return Response(messageId: plain[0],
                                commandId: plain[1],
                                payload: Array(plain.dropFirst(2)),
                                checksumValid: crcOK,
                                isEncrypted: isEncrypted)
            }

            // 首片
            if isFirst && !isFragmented {
                buffer = body
                collecting = true
                return nil
            }
            // 续片
            if isFragmented && !isFirst {
                buffer.append(contentsOf: body)
                collecting = true
                return nil
            }
            // 末片（bit0 + bit1 同时置位）
            if isFragmented && isFirst {
                buffer.append(contentsOf: body)
                var plain = buffer
                if !iv.isEmpty && !key.isEmpty {
                    plain = try AES128CBC.decrypt(buffer, iv: iv, key: key)
                }
                buffer.removeAll()
                collecting = false
                guard plain.count >= 2 else { return nil }
                return Response(messageId: plain[0],
                                commandId: plain[1],
                                payload: Array(plain.dropFirst(2)),
                                checksumValid: crcOK,
                                isEncrypted: isEncrypted)
            }
            return nil
        }
    }
}
