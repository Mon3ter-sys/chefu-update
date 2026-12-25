import Foundation
import PlateCoreC

/// 车牌校验结果
public enum PlateCheckResult: Int32, CaseIterable {
    case ok = 0
    case badLength = 1
    case badProvince = 2
    case badCharset = 3
    case badEncoding = 4

    public var message: String {
        switch self {
        case .ok:          return "合法"
        case .badLength:   return "长度不对"
        case .badProvince: return "省份汉字不合法"
        case .badCharset:  return "含非法字符（如 I / O）"
        case .badEncoding: return "编码不合法"
        }
    }
}

/// 车牌核心逻辑的 Swift 门面，底层实现是 C（与 Android 端共用同一份算法）
public struct PlateValidator {

    public init() {}

    /// 详细校验
    public func check(_ plate: String) -> PlateCheckResult {
        let bytes = Array(plate.utf8)
        let code = bytes.withUnsafeBufferPointer { buf -> Int32 in
            guard let base = buf.baseAddress else {
                return plate_check_detail(nil, 0)
            }
            return base.withMemoryRebound(to: CChar.self, capacity: buf.count) { ptr in
                plate_check_detail(ptr, buf.count)
            }
        }
        return PlateCheckResult(rawValue: code) ?? .badEncoding
    }

    /// 是否合法
    public func isValid(_ plate: String) -> Bool {
        check(plate) == .ok
    }

    /// 多帧投票置信度
    public func confidence(yesVotes: Int, totalVotes: Int) -> Double {
        plate_vote_confidence(Int32(yesVotes), Int32(totalVotes))
    }

    /// 易混字符归一化（O→0, I→1）
    public func normalize(_ plate: String) -> String {
        let bytes = Array(plate.utf8)
        var out = [CChar](repeating: 0, count: bytes.count + 1)
        let written = bytes.withUnsafeBufferPointer { src -> Int32 in
            out.withUnsafeMutableBufferPointer { dst -> Int32 in
                guard let srcBase = src.baseAddress, let dstBase = dst.baseAddress else { return 0 }
                return srcBase.withMemoryRebound(to: CChar.self, capacity: src.count) { srcPtr in
                    plate_normalize(
                        srcPtr,
                        src.count,
                        dstBase,
                        dst.count
                    )
                }
            }
        }
        guard written > 0 else { return plate }
        return String(decoding: out.prefix(Int(written)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}