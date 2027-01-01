import CryptoKit
import Foundation

struct BinaryBuffer {
    var data: Data

    init(_ data: Data) {
        self.data = data
    }

    var count: Int { data.count }

    func readUInt8(_ offset: Int) -> UInt8 {
        precondition(offset >= 0 && offset < data.count)
        return data[offset]
    }

    func readUInt16(_ offset: Int) -> UInt16 {
        precondition(offset >= 0 && offset + 2 <= data.count)
        return data.withUnsafeBytes { raw in
            let b0 = UInt16(raw[offset])
            let b1 = UInt16(raw[offset + 1]) << 8
            return b0 | b1
        }
    }

    func readUInt32(_ offset: Int) -> UInt32 {
        precondition(offset >= 0 && offset + 4 <= data.count)
        return data.withUnsafeBytes { raw in
            let b0 = UInt32(raw[offset])
            let b1 = UInt32(raw[offset + 1]) << 8
            let b2 = UInt32(raw[offset + 2]) << 16
            let b3 = UInt32(raw[offset + 3]) << 24
            return b0 | b1 | b2 | b3
        }
    }

    func readInt32(_ offset: Int) -> Int32 {
        Int32(bitPattern: readUInt32(offset))
    }

    func readUInt64(_ offset: Int) -> UInt64 {
        precondition(offset >= 0 && offset + 8 <= data.count)
        return data.withUnsafeBytes { raw in
            var v: UInt64 = 0
            for i in 0..<8 {
                v |= UInt64(raw[offset + i]) << (i * 8)
            }
            return v
        }
    }

    func readDouble(_ offset: Int) -> Double {
        Double(bitPattern: readUInt64(offset))
    }

    func readLengthPrefixedString(_ offset: Int) -> (String, Int)? {
        guard offset + 4 <= data.count else { return nil }
        let len = Int(readUInt32(offset))
        guard len >= 0, offset + 4 + len <= data.count else { return nil }
        let sub = data.subdata(in: (offset + 4)..<(offset + 4 + len))
        let s = String(data: sub, encoding: .utf8) ?? String(decoding: sub, as: UTF8.self)
        return (s, offset + 4 + len)
    }

    func readVarInt(_ offset: Int) -> (Int, Int) {
        var val = 0
        var p = offset
        for _ in 0..<4 {
            guard p < data.count else { break }
            let byte = Int(data[p])
            p += 1
            val = (val << 7) | (byte & 0x7F)
            if (byte & 0x80) == 0 {
                return (val, p)
            }
        }
        return (val, p)
    }

    mutating func writeUInt8(_ offset: Int, _ value: UInt8) {
        precondition(offset >= 0 && offset < data.count)
        data[offset] = value
    }

    mutating func writeUInt16(_ offset: Int, _ value: UInt16) {
        precondition(offset >= 0 && offset + 2 <= data.count)
        data[offset] = UInt8(value & 0xFF)
        data[offset + 1] = UInt8((value >> 8) & 0xFF)
    }

    mutating func writeUInt32(_ offset: Int, _ value: UInt32) {
        precondition(offset >= 0 && offset + 4 <= data.count)
        data[offset] = UInt8(value & 0xFF)
        data[offset + 1] = UInt8((value >> 8) & 0xFF)
        data[offset + 2] = UInt8((value >> 16) & 0xFF)
        data[offset + 3] = UInt8((value >> 24) & 0xFF)
    }

    mutating func writeInt32(_ offset: Int, _ value: Int32) {
        writeUInt32(offset, UInt32(bitPattern: value))
    }

    mutating func writeUInt64(_ offset: Int, _ value: UInt64) {
        precondition(offset >= 0 && offset + 8 <= data.count)
        for i in 0..<8 {
            data[offset + i] = UInt8((value >> (i * 8)) & 0xFF)
        }
    }

    mutating func writeDouble(_ offset: Int, _ value: Double) {
        writeUInt64(offset, value.bitPattern)
    }

    mutating func replaceLengthPrefixedString(at offset: Int, with newString: String) {
        let oldLen = Int(readUInt32(offset))
        let newBytes = Data(newString.utf8)
        var replacement = Data(capacity: 4 + newBytes.count)
        let newLen = UInt32(newBytes.count)
        replacement.append(UInt8(newLen & 0xFF))
        replacement.append(UInt8((newLen >> 8) & 0xFF))
        replacement.append(UInt8((newLen >> 16) & 0xFF))
        replacement.append(UInt8((newLen >> 24) & 0xFF))
        replacement.append(newBytes)
        data.replaceSubrange(offset..<(offset + 4 + oldLen), with: replacement)
    }

    func findAllUInt32(_ target: UInt32, startingAt start: Int = 0) -> [Int] {
        guard data.count >= 4, start <= data.count - 4 else { return [] }
        let b0 = UInt8(target & 0xFF)
        let b1 = UInt8((target >> 8) & 0xFF)
        let b2 = UInt8((target >> 16) & 0xFF)
        let b3 = UInt8((target >> 24) & 0xFF)
        var hits: [Int] = []
        data.withUnsafeBytes { raw in
            let ptr = raw.bindMemory(to: UInt8.self)
            let limit = data.count - 4
            var i = start
            while i <= limit {
                if ptr[i] == b0 && ptr[i + 1] == b1 && ptr[i + 2] == b2 && ptr[i + 3] == b3 {
                    hits.append(i)
                }
                i += 1
            }
        }
        return hits
    }

    func findBytes(_ pattern: [UInt8], startingAt start: Int = 0) -> Int? {
        guard !pattern.isEmpty, data.count >= pattern.count, start <= data.count - pattern.count else {
            return nil
        }
        return data.withUnsafeBytes { raw in
            let ptr = raw.bindMemory(to: UInt8.self)
            let limit = data.count - pattern.count
            var i = start
            while i <= limit {
                var matched = true
                for j in 0..<pattern.count {
                    if ptr[i + j] != pattern[j] {
                        matched = false
                        break
                    }
                }
                if matched { return i }
                i += 1
            }
            return nil
        }
    }

    static func md5Hex(_ input: Data) -> String {
        let digest = Insecure.MD5.hash(data: input)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
