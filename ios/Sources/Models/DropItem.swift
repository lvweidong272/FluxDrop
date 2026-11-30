import Foundation
import CryptoKit

enum DropItemType: String, Codable, CaseIterable, Equatable {
    case note
    case code
    case link
    case file
    case image

    var label: String {
        switch self {
        case .note: return "文本"
        case .code: return "取件码"
        case .link: return "链接"
        case .file: return "文件"
        case .image: return "图片"
        }
    }

    /// Official Apple SF Symbols 5 Vector Names (Zero Emoji)
    var sfSymbol: String {
        switch self {
        case .note: return "doc.text.fill"
        case .code: return "checkmark.shield.fill"
        case .link: return "link"
        case .file: return "folder.fill"
        case .image: return "photo.fill"
        }
    }
}

enum TTLPreset: String, Codable, CaseIterable, Identifiable {
    case hours24 = "1d"
    case days7 = "7d"
    case days30 = "30d"
    case forever = "forever"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .hours24: return "1天"
        case .days7: return "7天"
        case .days30: return "30天"
        case .forever: return "永久保存"
        }
    }

    var hours: Double? {
        switch self {
        case .hours24: return 24
        case .days7: return 24 * 7
        case .days30: return 24 * 30
        case .forever: return nil
        }
    }
}

enum DropFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case note = "文本"
    case link = "链接"
    case image = "图片"
    case file = "文件"
    case pinned = "永久保存"

    var id: String { rawValue }
}

enum LifeStatus {
    case pinned
    case active
    case urgent
    case expired
}

struct DropItem: Identifiable, Codable, Equatable {
    static let autoSyncMaxMB: Double = 2.0

    var id: UUID = UUID()
    var type: DropItemType
    var title: String
    var content: String
    var subtitle: String?
    var domain: String?
    var fileExt: String?
    var localFileName: String?
    var sizeMB: Double
    var createdAt: Date
    var ttlHours: Double?
    var expiresAt: Date?
    var pinned: Bool
    var topped: Bool = false

    // V2 Cross-Device Sync & SHA-256 On-Demand Transfer Metadata (All Optional for 100% backward compatibility)
    var sha256: String? = nil
    var previewBase64: String? = nil
    var remotePendingDownload: Bool? = nil
    var originDevice: String? = nil
    var updatedAt: Date? = nil

    var isPendingLargeDownload: Bool {
        remotePendingDownload == true && localFileName == nil
    }

    var lifeStatus: LifeStatus {
        if pinned || expiresAt == nil { return .pinned }
        guard let exp = expiresAt else { return .pinned }
        let rem = exp.timeIntervalSinceNow
        if rem <= 0 { return .expired }
        if rem < 6 * 3600 { return .urgent }
        return .active
    }

    var lifeLabel: String {
        switch lifeStatus {
        case .pinned:
            return "永久保存"
        case .expired:
            return "已过期"
        case .urgent, .active:
            guard let exp = expiresAt else { return "永久保存" }
            let days = max(1, Int(ceil(exp.timeIntervalSinceNow / 86400)))
            return "\(days)天后过期"
        }
    }

    var formattedSize: String {
        if sizeMB <= 0.001 { return "0 MB" }
        if sizeMB >= 1024 { return String(format: "%.1f GB", sizeMB / 1024.0) }
        if sizeMB < 0.1 { return "\(max(1, Int(sizeMB * 1024))) KB" }
        return String(format: "%.1f MB", sizeMB)
    }

    var timeDisplay: String {
        let formatter = DateFormatter()
        if Calendar.current.isDateInToday(createdAt) {
            formatter.dateFormat = "'今天' HH:mm"
        } else if Calendar.current.isDateInYesterday(createdAt) {
            formatter.dateFormat = "'昨天' HH:mm"
        } else {
            formatter.dateFormat = "MM-dd HH:mm"
        }
        return formatter.string(from: createdAt)
    }
}

enum CryptoHasher {
    static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func vaultId(for rawSyncKey: String) -> String {
        let normalized = rawSyncKey
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !normalized.isEmpty else { return "" }
        let salted = Data(("FluxDropVaultV2::" + normalized).utf8)
        return sha256Hex(of: salted)
    }
}

enum DropClassifier {
    static func classify(text raw: String, ttl: TTLPreset) -> DropItem {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()
        let pinned = ttl == .forever
        let expiresAt = ttl.hours.map { now.addingTimeInterval($0 * 3600) }

        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue),
           let match = detector.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
           let range = Range(match.range, in: trimmed),
           let url = match.url {
            let urlStr = String(trimmed[range])
            let rest = trimmed.replacingOccurrences(of: urlStr, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            let domain = (url.host ?? "项目链接").replacingOccurrences(of: "www.", with: "")
            return DropItem(
                type: .link,
                title: rest.isEmpty ? domain : rest,
                content: urlStr,
                domain: domain,
                sizeMB: 0.05,
                createdAt: now,
                ttlHours: ttl.hours,
                expiresAt: expiresAt,
                pinned: pinned,
                originDevice: "iPhone",
                updatedAt: now
            )
        }

        let codeKeywords = ["验证码", "取件码", "提取码", "code", "pin"]
        let lower = trimmed.lowercased()
        if trimmed.count <= 48 && (codeKeywords.contains(where: { lower.contains($0) }) || trimmed.range(of: #"^\d{4,8}$"#, options: .regularExpression) != nil) {
            var extracted = trimmed
            if let r = trimmed.range(of: #"\d-\d-\d{3,4}|\d{4,8}"#, options: .regularExpression) {
                extracted = String(trimmed[r])
            }
            return DropItem(
                type: .code,
                title: trimmed.contains("码") ? trimmed : "取件码：\(extracted)",
                content: extracted,
                sizeMB: 0.02,
                createdAt: now,
                ttlHours: ttl.hours,
                expiresAt: expiresAt,
                pinned: pinned,
                originDevice: "iPhone",
                updatedAt: now
            )
        }

        let firstLine = trimmed.components(separatedBy: .newlines).first ?? trimmed
        let title = firstLine.count > 24 ? String(firstLine.prefix(24)) + "…" : firstLine
        return DropItem(
            type: .note,
            title: title,
            content: trimmed,
            sizeMB: max(0.02, Double(trimmed.utf8.count) / 1_048_576.0),
            createdAt: now,
            ttlHours: ttl.hours,
            expiresAt: expiresAt,
            pinned: pinned,
            originDevice: "iPhone",
            updatedAt: now
        )
    }
}
