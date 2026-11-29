import SwiftUI
import UIKit

enum ToastKind {
    case send, pin, burn, copy, info
}

struct ToastBanner: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let sfSymbol: String
}

@MainActor
final class DropStore: ObservableObject {
    @Published var items: [DropItem] = []
    @Published var activeFilter: DropFilter = .all
    @Published var searchText: String = ""
    @Published var defaultTTL: TTLPreset = .days7
    @Published var activeToast: ToastBanner?
    @Published var undoState: (item: DropItem, index: Int)?

    private let fileManager = FileManager.default
    private var toastTask: Task<Void, Never>?
    private var undoTask: Task<Void, Never>?

    private var vaultDirectory: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("FluxDropVaultV2", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var metadataURL: URL {
        vaultDirectory.appendingPathComponent("items.json")
    }

    init() { load() }

    func count(for filter: DropFilter) -> Int {
        switch filter {
        case .all: return items.count
        case .note: return items.filter { $0.type == .note || $0.type == .code }.count
        case .image: return items.filter { $0.type == .image }.count
        case .file: return items.filter { $0.type == .file }.count
        case .link: return items.filter { $0.type == .link }.count
        case .pinned: return items.filter { $0.pinned }.count
        }
    }

    var filteredItems: [DropItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return items.filter { item in
            switch activeFilter {
            case .all: break
            case .note: if !(item.type == .note || item.type == .code) { return false }
            case .image: if item.type != .image { return false }
            case .file: if item.type != .file { return false }
            case .link: if item.type != .link { return false }
            case .pinned: if !item.pinned { return false }
            }
            if q.isEmpty { return true }
            return item.title.lowercased().contains(q) || item.content.lowercased().contains(q)
        }
    }

    var expiredItems: [DropItem] { items.filter { $0.lifeStatus == .expired } }
    var sealedItems: [DropItem] { items.filter { $0.pinned } }
    var cleanableItems: [DropItem] { items.filter { !$0.pinned } }

    var expiredMB: Double { expiredItems.reduce(0) { $0 + $1.sizeMB } }
    var sealedMB: Double { sealedItems.reduce(0) { $0 + $1.sizeMB } }

    func localURL(for item: DropItem) -> URL? {
        guard let name = item.localFileName else { return nil }
        let url = vaultDirectory.appendingPathComponent(name)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func showToast(_ text: String, symbol: String = "checkmark.circle.fill") {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            activeToast = ToastBanner(text: text, sfSymbol: symbol)
        }
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_100_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                activeToast = nil
            }
        }
    }

    func addText(_ raw: String, ttl: TTLPreset? = nil) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let chosen = ttl ?? defaultTTL
        let item = DropClassifier.classify(text: trimmed, ttl: chosen)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            insertRespectingTopped(item)
        }
        save()
        Haptics.medium()
        showToast(chosen == .forever ? "已设为永久保存" : "已发送 · \(chosen.shortLabel)后过期", symbol: "paperplane.fill")
    }

    func importFile(from sourceURL: URL, ttl: TTLPreset? = nil) {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }

        let chosen = ttl ?? defaultTTL
        let fileName = sourceURL.lastPathComponent
        let storedName = "\(UUID().uuidString)_\(fileName)"
        let destURL = vaultDirectory.appendingPathComponent(storedName)

        do {
            try fileManager.copyItem(at: sourceURL, to: destURL)
            let attrs = try fileManager.attributesOfItem(atPath: destURL.path)
            let bytes = (attrs[.size] as? NSNumber)?.doubleValue ?? 102400
            let mb = max(0.1, bytes / 1_048_576.0)
            let now = Date()
            let item = DropItem(
                type: .file,
                title: fileName,
                content: "本地存入文件",
                fileExt: sourceURL.pathExtension.uppercased(),
                localFileName: storedName,
                sizeMB: mb,
                createdAt: now,
                ttlHours: chosen.hours,
                expiresAt: chosen.hours.map { now.addingTimeInterval($0 * 3600) },
                pinned: chosen == .forever
            )
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                items.insert(item, at: 0)
            }
            save()
            Haptics.success()
            showToast("文件已存入 · \(item.formattedSize)", symbol: "folder.fill")
        } catch {
            Haptics.warning()
            showToast("文件导入失败", symbol: "exclamationmark.circle.fill")
        }
    }

    func importImage(data: Data, suggestedName: String = "旅行照片.jpg", ttl: TTLPreset? = nil) {
        let chosen = ttl ?? defaultTTL
        let storedName = "\(UUID().uuidString)_\(suggestedName)"
        let destURL = vaultDirectory.appendingPathComponent(storedName)
        do {
            try data.write(to: destURL)
            let mb = max(0.2, Double(data.count) / 1_048_576.0)
            let now = Date()
            let item = DropItem(
                type: .image,
                title: suggestedName,
                content: "相册上传图片",
                localFileName: storedName,
                sizeMB: mb,
                createdAt: now,
                ttlHours: chosen.hours,
                expiresAt: chosen.hours.map { now.addingTimeInterval($0 * 3600) },
                pinned: chosen == .forever
            )
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                items.insert(item, at: 0)
            }
            save()
            Haptics.success()
            showToast("图片已存入 · \(item.formattedSize)", symbol: "photo.fill")
        } catch {
            Haptics.warning()
        }
    }

    func copyToClipboard(_ text: String) {
        UIPasteboard.general.string = text
        Haptics.light()
        showToast("已复制到剪贴板", symbol: "doc.on.doc.fill")
    }

    private func insertRespectingTopped(_ item: DropItem) {
        if item.topped {
            items.insert(item, at: 0)
        } else if let firstNormal = items.firstIndex(where: { !$0.topped }) {
            items.insert(item, at: firstNormal)
        } else {
            items.append(item)
        }
    }

    func toggleTop(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        var target = items[idx]
        target.topped.toggle()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.88)) {
            items.remove(at: idx)
            if target.topped {
                items.insert(target, at: 0)
            } else if let firstNormal = items.firstIndex(where: { !$0.topped }) {
                items.insert(target, at: firstNormal)
            } else {
                items.append(target)
            }
        }
        save()
        Haptics.success()
        showToast(target.topped ? "已置顶至列表顶部" : "已取消置顶", symbol: "arrow.up.to.line")
    }

    func moveItem(draggedID: UUID, to destinationID: UUID) {
        guard draggedID != destinationID,
              let fromIdx = items.firstIndex(where: { $0.id == draggedID }),
              let toIdx = items.firstIndex(where: { $0.id == destinationID }) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
            let moved = items.remove(at: fromIdx)
            items.insert(moved, at: toIdx)
        }
        save()
        Haptics.light()
    }

    func togglePin(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let next = !items[idx].pinned
        withAnimation(.spring(response: 0.36, dampingFraction: 0.8)) {
            items[idx].pinned = next
            items[idx].ttlHours = next ? nil : 24 * 7
            items[idx].expiresAt = next ? nil : Date().addingTimeInterval(24 * 7 * 3600)
        }
        save()
        Haptics.success()
        showToast(next ? "已设为永久保存" : "已恢复 7 天保质期", symbol: "archivebox.fill")
    }

    func updateTTL(id: UUID, preset: TTLPreset) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            items[idx].pinned = preset == .forever
            items[idx].ttlHours = preset.hours
            items[idx].expiresAt = preset.hours.map { Date().addingTimeInterval($0 * 3600) }
        }
        save()
        Haptics.light()
    }

    func delete(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let removed = items[idx]
        withAnimation(.spring(response: 0.34, dampingFraction: 0.90)) {
            items.remove(at: idx)
            undoState = (removed, idx)
        }
        save()
        Haptics.warning()

        // Auto-dismiss Undo snackbar after 5 seconds (and clean up local file if not undone)
        undoTask?.cancel()
        undoTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            if let pending = undoState, pending.item.id == removed.id {
                if let local = removed.localFileName {
                    try? fileManager.removeItem(at: vaultDirectory.appendingPathComponent(local))
                }
                withAnimation(.easeOut(duration: 0.25)) {
                    undoState = nil
                }
            }
        }
    }

    func undoLastDelete() {
        guard let pending = undoState else { return }
        undoTask?.cancel()
        let insertIdx = min(max(0, pending.index), items.count)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.88)) {
            items.insert(pending.item, at: insertIdx)
            undoState = nil
        }
        save()
        Haptics.success()
        showToast("已撤销删除", symbol: "arrow.uturn.backward.circle.fill")
    }

    func purgeExpired() {
        let exp = expiredItems
        guard !exp.isEmpty else { return }
        let freed = exp.reduce(0) { $0 + $1.sizeMB }
        for item in exp {
            if let local = item.localFileName {
                try? fileManager.removeItem(at: vaultDirectory.appendingPathComponent(local))
            }
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            items.removeAll { $0.lifeStatus == .expired }
        }
        save()
        Haptics.warning()
        showToast(String(format: "已清理 %d 项 · 释放 %.1f MB", exp.count, freed), symbol: "trash.fill")
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: metadataURL, options: .atomic)
        }
    }

    private func load() {
        if let data = try? Data(contentsOf: metadataURL),
           let decoded = try? JSONDecoder().decode([DropItem].self, from: data) {
            self.items = decoded
            return
        }
        let now = Date()
        let d: TimeInterval = 86400
        self.items = [
            DropItem(type: .note, title: "会议纪要要点", content: "确认极简视觉规范与自动过期清理策略。", sizeMB: 0.4, createdAt: now.addingTimeInterval(-1800), ttlHours: 24 * 7, expiresAt: now.addingTimeInterval(7 * d), pinned: false),
            DropItem(type: .link, title: "项目链接", content: "https://developer.apple.com/design/human-interface-guidelines", domain: "developer.apple.com", sizeMB: 0.2, createdAt: now.addingTimeInterval(-20 * 3600), ttlHours: 24 * 7, expiresAt: now.addingTimeInterval(7 * d), pinned: false),
            DropItem(type: .code, title: "取件码：5827", content: "5827", sizeMB: 0.1, createdAt: now.addingTimeInterval(-22 * 3600), ttlHours: 24, expiresAt: now.addingTimeInterval(24 * 3600), pinned: false),
            DropItem(type: .file, title: "设计稿.zip", content: "UI 矢量图标资源包", fileExt: "ZIP", sizeMB: 12.4, createdAt: now.addingTimeInterval(-26 * 3600), ttlHours: 24 * 30, expiresAt: now.addingTimeInterval(30 * d), pinned: false),
            DropItem(type: .note, title: "重要资料", content: "常用开票税号：91310115MA1K4X928U", sizeMB: 2.6, createdAt: now.addingTimeInterval(-3 * d), ttlHours: nil, expiresAt: nil, pinned: true),
            DropItem(type: .file, title: "旧版演示录屏_raw.mp4", content: "到期临时大文件", fileExt: "MP4", sizeMB: 68.5, createdAt: now.addingTimeInterval(-5 * d), ttlHours: 24, expiresAt: now.addingTimeInterval(-2 * d), pinned: false)
        ]
        save()
    }
}
