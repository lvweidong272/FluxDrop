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

    // Cross-Device Sync State
    @Published var syncKey: String {
        didSet { UserDefaults.standard.set(syncKey, forKey: "fluxdrop_sync_key_v2") }
    }
    @Published var syncEndpoint: String {
        didSet { UserDefaults.standard.set(syncEndpoint, forKey: "fluxdrop_sync_endpoint_v2") }
    }
    @Published var isSyncing: Bool = false
    @Published var syncConnected: Bool = false
    @Published var lastSyncStatusText: String = "未开启跨端配对"
    @Published var downloadingItemIDs: Set<UUID> = []

    private let fileManager = FileManager.default
    private var toastTask: Task<Void, Never>?
    private var undoTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?
    private var locallyDeletedIDs: Set<String> = []

    var isSyncConfigured: Bool {
        !syncKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !syncEndpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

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

    init() {
        self.syncKey = UserDefaults.standard.string(forKey: "fluxdrop_sync_key_v2") ?? ""
        self.syncEndpoint = UserDefaults.standard.string(forKey: "fluxdrop_sync_endpoint_v2") ?? "http://192.168.1.8:5178"
        if let deleted = UserDefaults.standard.stringArray(forKey: "fluxdrop_deleted_ids_v2") {
            self.locallyDeletedIDs = Set(deleted)
        }
        load()
        startSyncLoop()
    }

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

    func previewImage(for item: DropItem) -> UIImage? {
        if let url = localURL(for: item), let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        if let b64 = item.previewBase64, let data = Data(base64Encoded: b64) {
            return UIImage(data: data)
        }
        return nil
    }

    func showToast(_ text: String, symbol: String = "checkmark.circle.fill") {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            activeToast = ToastBanner(text: text, sfSymbol: symbol)
        }
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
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
        showToast(chosen == .forever ? "已设为永久保存" : "已存入 · \(chosen.shortLabel)后过期", symbol: "paperplane.fill")
        Task { await pushSingleItemToCloud(item) }
    }

    func renameItem(id: UUID, newTitle: String) {
        let clean = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let idx = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            items[idx].title = clean
            items[idx].updatedAt = Date()
        }
        save()
        Haptics.success()
        showToast("已重命名为「\(clean)」", symbol: "pencil.circle.fill")
        let updated = items[idx]
        Task { await pushSingleItemToCloud(updated) }
    }

    func importFile(from sourceURL: URL, ttl: TTLPreset? = nil) {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }

        let chosen = ttl ?? defaultTTL
        let fileName = sourceURL.lastPathComponent
        let storedName = "\(UUID().uuidString)_\(fileName)"
        let destURL = vaultDirectory.appendingPathComponent(storedName)

        do {
            let fileData = try Data(contentsOf: sourceURL)
            try fileData.write(to: destURL, options: .atomic)
            let hash = CryptoHasher.sha256Hex(of: fileData)
            let mb = max(0.05, Double(fileData.count) / 1_048_576.0)
            let now = Date()
            let item = DropItem(
                type: .file,
                title: fileName,
                content: "文件大小 \(String(format: "%.2f MB", mb)) · SHA-256: \(hash.prefix(12))…",
                fileExt: sourceURL.pathExtension.uppercased(),
                localFileName: storedName,
                sizeMB: mb,
                createdAt: now,
                ttlHours: chosen.hours,
                expiresAt: chosen.hours.map { now.addingTimeInterval($0 * 3600) },
                pinned: chosen == .forever,
                sha256: hash,
                remotePendingDownload: false,
                originDevice: "iPhone",
                updatedAt: now
            )
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                insertRespectingTopped(item)
            }
            save()
            Haptics.success()
            showToast("文件已存入 · \(item.formattedSize)", symbol: "folder.fill")
            Task { await pushSingleItemToCloud(item, binaryData: fileData) }
        } catch {
            Haptics.warning()
            showToast("文件导入失败", symbol: "exclamationmark.circle.fill")
        }
    }

    func importImage(data: Data, customName: String? = nil, ttl: TTLPreset? = nil) {
        let chosen = ttl ?? defaultTTL
        let now = Date()
        let hash = CryptoHasher.sha256Hex(of: data)
        let storedName = "\(UUID().uuidString)_img.jpg"
        let destURL = vaultDirectory.appendingPathComponent(storedName)

        do {
            try data.write(to: destURL, options: .atomic)
            let mb = max(0.1, Double(data.count) / 1_048_576.0)
            let timeStr: String = {
                let f = DateFormatter()
                f.dateFormat = "HH:mm"
                return f.string(from: now)
            }()
            let initialTitle = customName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? customName!
                : "图片 · \(timeStr)"

            let item = DropItem(
                type: .image,
                title: initialTitle,
                content: "正在离线识别图片特征…",
                fileExt: "JPG",
                localFileName: storedName,
                sizeMB: mb,
                createdAt: now,
                ttlHours: chosen.hours,
                expiresAt: chosen.hours.map { now.addingTimeInterval($0 * 3600) },
                pinned: chosen == .forever,
                sha256: hash,
                remotePendingDownload: false,
                originDevice: "iPhone",
                updatedAt: now
            )
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                insertRespectingTopped(item)
            }
            save()
            Haptics.success()
            showToast("图片已存入 · 智能识别中", symbol: "photo.fill")

            // Run On-Device Free Apple Vision Recognition asynchronously so UI never stutters!
            let itemID = item.id
            Task {
                let analysis = await SmartImageAnalyzer.analyze(imageData: data, createdAt: now)
                if let idx = self.items.firstIndex(where: { $0.id == itemID }) {
                    if customName == nil {
                        self.items[idx].title = analysis.smartTitle
                    }
                    self.items[idx].content = analysis.extractedText
                    self.items[idx].previewBase64 = analysis.previewBase64
                    self.items[idx].updatedAt = Date()
                    self.save()
                    await self.pushSingleItemToCloud(self.items[idx], binaryData: data)
                }
            }
        } catch {
            Haptics.warning()
            showToast("图片保存失败", symbol: "exclamationmark.circle.fill")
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
        target.updatedAt = Date()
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
        Task { await pushSingleItemToCloud(target) }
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
        let now = Date()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.8)) {
            items[idx].pinned = next
            items[idx].ttlHours = next ? nil : 24 * 7
            items[idx].expiresAt = next ? nil : now.addingTimeInterval(24 * 7 * 3600)
            items[idx].updatedAt = now
        }
        save()
        Haptics.success()
        showToast(next ? "已设为永久保存" : "已恢复 7 天保质期", symbol: "bookmark.fill")
        let updated = items[idx]
        Task { await pushSingleItemToCloud(updated) }
    }

    func updateTTL(id: UUID, preset: TTLPreset) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let now = Date()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            items[idx].pinned = preset == .forever
            items[idx].ttlHours = preset.hours
            items[idx].expiresAt = preset.hours.map { now.addingTimeInterval($0 * 3600) }
            items[idx].updatedAt = now
        }
        save()
        Haptics.light()
        let updated = items[idx]
        Task { await pushSingleItemToCloud(updated) }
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

        undoTask?.cancel()
        undoTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            if let pending = undoState, pending.item.id == removed.id {
                if let local = removed.localFileName {
                    try? fileManager.removeItem(at: vaultDirectory.appendingPathComponent(local))
                }
                recordDeletedID(removed.id)
                withAnimation(.easeOut(duration: 0.25)) {
                    undoState = nil
                }
                await pushDeleteToCloud(id: removed.id)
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
            recordDeletedID(item.id)
            Task { await pushDeleteToCloud(id: item.id) }
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            items.removeAll { $0.lifeStatus == .expired }
        }
        save()
        Haptics.warning()
        showToast(String(format: "已清理 %d 项 · 释放 %.1f MB", exp.count, freed), symbol: "trash.fill")
    }

    // MARK: - Cross-Device Sync & SHA-256 On-Demand Large File Transfer

    func generateRandomSyncKey() -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let p1 = String((0..<4).map { _ in chars.randomElement()! })
        let p2 = String((0..<4).map { _ in chars.randomElement()! })
        return "FD-\(p1)-\(p2)"
    }

    private func startSyncLoop() {
        pollTask?.cancel()
        pollTask = Task {
            while !Task.isCancelled {
                if isSyncConfigured {
                    await syncNow(silent: true)
                }
                try? await Task.sleep(nanoseconds: 4_500_000_000)
            }
        }
    }

    func syncNow(silent: Bool = false) async {
        let endpoint = SyncTransport.normalizedEndpoint(syncEndpoint)
        let vaultId = CryptoHasher.vaultId(for: syncKey)
        guard !endpoint.isEmpty, !vaultId.isEmpty else {
            syncConnected = false
            lastSyncStatusText = "未配置配对密钥"
            return
        }

        if !silent { isSyncing = true }
        defer { if !silent { isSyncing = false } }

        do {
            let remote = try await SyncTransport.fetchVault(endpoint: endpoint, vaultId: vaultId)
            syncConnected = true

            // 1. Apply remote deletions
            if let delList = remote.deletedIds, !delList.isEmpty {
                let delSet = Set(delList.map { $0.lowercased() })
                let beforeCount = items.count
                items.removeAll { delSet.contains($0.id.uuidString.lowercased()) }
                if items.count != beforeCount { save() }
            }

            let remoteMap = Dictionary(uniqueKeysWithValues: remote.items.map { ($0.id.lowercased(), $0) })

            // 2. Push any local items missing or newer than remote
            for localItem in items {
                let idLower = localItem.id.uuidString.lowercased()
                if locallyDeletedIDs.contains(idLower) { continue }
                let localUpd = Int64((localItem.updatedAt ?? localItem.createdAt).timeIntervalSince1970 * 1000)
                if let rem = remoteMap[idLower] {
                    if localUpd > rem.updatedAtMs + 500 {
                        await pushSingleItemToCloud(localItem)
                    }
                } else {
                    await pushSingleItemToCloud(localItem)
                }
            }

            // 3. Merge remote items into local store (<2MB auto-download, >=2MB metadata + SHA-256 on-demand!)
            var changed = false
            for rem in remote.items {
                guard let uuid = UUID(uuidString: rem.id) else { continue }
                let idLower = uuid.uuidString.lowercased()
                if locallyDeletedIDs.contains(idLower) { continue }

                if let existingIdx = items.firstIndex(where: { $0.id == uuid }) {
                    let localUpd = Int64((items[existingIdx].updatedAt ?? items[existingIdx].createdAt).timeIntervalSince1970 * 1000)
                    if rem.updatedAtMs > localUpd + 500 {
                        items[existingIdx].title = rem.title
                        items[existingIdx].content = rem.content
                        items[existingIdx].pinned = rem.pinned
                        items[existingIdx].topped = rem.topped
                        items[existingIdx].ttlHours = rem.ttlHours
                        items[existingIdx].expiresAt = rem.expiresAtMs.map { Date(timeIntervalSince1970: Double($0) / 1000.0) }
                        items[existingIdx].updatedAt = Date(timeIntervalSince1970: Double(rem.updatedAtMs) / 1000.0)
                        changed = true
                    }
                } else {
                    let itemType = DropItemType(rawValue: rem.type) ?? .note
                    var matchedLocalFile: String? = nil

                    // SHA-256 Local Deduplication Check!
                    if let sha = rem.sha256, !sha.isEmpty,
                       let sameHashItem = items.first(where: { $0.sha256 == sha && $0.localFileName != nil }) {
                        matchedLocalFile = sameHashItem.localFileName
                    }

                    let needsBinary = rem.hasBlob && matchedLocalFile == nil
                    let isLargeFile = rem.sizeMB > DropItem.autoSyncMaxMB

                    let newItem = DropItem(
                        id: uuid,
                        type: itemType,
                        title: rem.title,
                        content: rem.content,
                        domain: rem.domain,
                        fileExt: rem.fileExt,
                        localFileName: matchedLocalFile,
                        sizeMB: rem.sizeMB,
                        createdAt: Date(timeIntervalSince1970: Double(rem.createdAtMs) / 1000.0),
                        ttlHours: rem.ttlHours,
                        expiresAt: rem.expiresAtMs.map { Date(timeIntervalSince1970: Double($0) / 1000.0) },
                        pinned: rem.pinned,
                        topped: rem.topped,
                        sha256: rem.sha256,
                        previewBase64: rem.previewBase64,
                        remotePendingDownload: needsBinary && isLargeFile,
                        originDevice: rem.originDevice ?? "PC",
                        updatedAt: Date(timeIntervalSince1970: Double(rem.updatedAtMs) / 1000.0)
                    )
                    insertRespectingTopped(newItem)
                    changed = true

                    // Auto-sync small files/images (< 2 MB) silently in background!
                    if needsBinary && !isLargeFile, let sha = rem.sha256 {
                        Task {
                            await self.autoDownloadSmallBlob(itemID: uuid, sha256: sha, suggestedName: rem.originalFileName ?? rem.title)
                        }
                    }
                }
            }

            if changed { save() }
            let f = DateFormatter()
            f.dateFormat = "HH:mm:ss"
            lastSyncStatusText = "已连接 · 最近同步 \(f.string(from: Date()))"
            if !silent {
                showToast("跨端闪存舱已同步", symbol: "arrow.triangle.2.circlepath.circle.fill")
            }
        } catch {
            syncConnected = false
            lastSyncStatusText = "等待对端在线 (\(syncEndpoint))"
            if !silent {
                showToast("暂未连上同步端，请确认电脑端已打开", symbol: "wifi.exclamationmark")
            }
        }
    }

    private func autoDownloadSmallBlob(itemID: UUID, sha256: String, suggestedName: String) async {
        let endpoint = SyncTransport.normalizedEndpoint(syncEndpoint)
        let vaultId = CryptoHasher.vaultId(for: syncKey)
        guard !endpoint.isEmpty, !vaultId.isEmpty else { return }
        do {
            let verifiedData = try await SyncTransport.downloadAndVerifyBlob(endpoint: endpoint, vaultId: vaultId, expectedSha256: sha256)
            let safeName = suggestedName.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "\\", with: "_")
            let storedName = "\(UUID().uuidString)_\(safeName)"
            try verifiedData.write(to: vaultDirectory.appendingPathComponent(storedName), options: .atomic)
            if let idx = items.firstIndex(where: { $0.id == itemID }) {
                items[idx].localFileName = storedName
                items[idx].remotePendingDownload = false
                save()
            }
        } catch {
            // Leave available for manual retry if transient error
        }
    }

    func downloadPendingLargeFile(id: UUID) async {
        guard let idx = items.firstIndex(where: { $0.id == id }),
              let sha = items[idx].sha256, !sha.isEmpty else { return }
        let endpoint = SyncTransport.normalizedEndpoint(syncEndpoint)
        let vaultId = CryptoHasher.vaultId(for: syncKey)
        guard !endpoint.isEmpty, !vaultId.isEmpty else {
            showToast("请先配置跨端配对密钥", symbol: "key.fill")
            return
        }

        downloadingItemIDs.insert(id)
        defer { downloadingItemIDs.remove(id) }

        let title = items[idx].title
        let ext = items[idx].fileExt?.lowercased() ?? "bin"
        do {
            let verifiedData = try await SyncTransport.downloadAndVerifyBlob(endpoint: endpoint, vaultId: vaultId, expectedSha256: sha)
            let safeBase = title.replacingOccurrences(of: "/", with: "_")
            let fileName = safeBase.contains(".") ? safeBase : "\(safeBase).\(ext)"
            let storedName = "\(UUID().uuidString)_\(fileName)"
            try verifiedData.write(to: vaultDirectory.appendingPathComponent(storedName), options: .atomic)

            if let currentIdx = items.firstIndex(where: { $0.id == id }) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    items[currentIdx].localFileName = storedName
                    items[currentIdx].remotePendingDownload = false
                }
                save()
            }
            Haptics.success()
            showToast("下载完成 · SHA-256 哈希校验通过", symbol: "checkmark.shield.fill")
        } catch {
            Haptics.warning()
            showToast("下载或哈希校验失败，请重试", symbol: "exclamationmark.triangle.fill")
        }
    }

    private func pushSingleItemToCloud(_ item: DropItem, binaryData: Data? = nil) async {
        let endpoint = SyncTransport.normalizedEndpoint(syncEndpoint)
        let vaultId = CryptoHasher.vaultId(for: syncKey)
        guard !endpoint.isEmpty, !vaultId.isEmpty else { return }

        var rawData = binaryData
        if rawData == nil, let url = localURL(for: item) {
            rawData = try? Data(contentsOf: url)
        }

        var sha = item.sha256
        if sha == nil, let d = rawData {
            sha = CryptoHasher.sha256Hex(of: d)
        }

        if let d = rawData, let validSha = sha {
            try? await SyncTransport.uploadBlob(endpoint: endpoint, vaultId: vaultId, sha256: validSha, data: d)
        }

        let dto = RemoteSyncItemDTO(
            id: item.id.uuidString.lowercased(),
            type: item.type.rawValue,
            title: item.title,
            content: item.content,
            domain: item.domain,
            fileExt: item.fileExt,
            originalFileName: item.title,
            sizeMB: item.sizeMB,
            createdAtMs: Int64(item.createdAt.timeIntervalSince1970 * 1000),
            ttlHours: item.ttlHours,
            expiresAtMs: item.expiresAt.map { Int64($0.timeIntervalSince1970 * 1000) },
            pinned: item.pinned,
            topped: item.topped,
            sha256: sha,
            hasBlob: rawData != nil || item.remotePendingDownload == true,
            previewBase64: item.previewBase64,
            originDevice: item.originDevice ?? "iPhone",
            updatedAtMs: Int64((item.updatedAt ?? item.createdAt).timeIntervalSince1970 * 1000)
        )
        try? await SyncTransport.pushItemMetadata(endpoint: endpoint, vaultId: vaultId, dto: dto)
    }

    private func pushDeleteToCloud(id: UUID) async {
        let endpoint = SyncTransport.normalizedEndpoint(syncEndpoint)
        let vaultId = CryptoHasher.vaultId(for: syncKey)
        guard !endpoint.isEmpty, !vaultId.isEmpty else { return }
        await SyncTransport.pushDelete(endpoint: endpoint, vaultId: vaultId, id: id)
    }

    private func recordDeletedID(_ id: UUID) {
        locallyDeletedIDs.insert(id.uuidString.lowercased())
        UserDefaults.standard.set(Array(locallyDeletedIDs.suffix(300)), forKey: "fluxdrop_deleted_ids_v2")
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
            DropItem(type: .note, title: "会议纪要要点", content: "确认极简视觉规范、跨端同密钥同步与 7 天自动清理策略。", sizeMB: 0.04, createdAt: now.addingTimeInterval(-1800), ttlHours: 24 * 7, expiresAt: now.addingTimeInterval(7 * d), pinned: false, originDevice: "iPhone"),
            DropItem(type: .link, title: "项目链接", content: "https://developer.apple.com/design/human-interface-guidelines", domain: "developer.apple.com", sizeMB: 0.02, createdAt: now.addingTimeInterval(-20 * 3600), ttlHours: 24 * 7, expiresAt: now.addingTimeInterval(7 * d), pinned: false, originDevice: "iPhone"),
            DropItem(type: .code, title: "取件码：5827", content: "5827", sizeMB: 0.01, createdAt: now.addingTimeInterval(-22 * 3600), ttlHours: 24, expiresAt: now.addingTimeInterval(24 * 3600), pinned: false, originDevice: "iPhone"),
            DropItem(type: .file, title: "设计稿.zip", content: "UI 矢量图标资源包", fileExt: "ZIP", sizeMB: 12.4, createdAt: now.addingTimeInterval(-26 * 3600), ttlHours: 24 * 30, expiresAt: now.addingTimeInterval(30 * d), pinned: false, originDevice: "PC"),
            DropItem(type: .note, title: "常用开票税号", content: "常用开票税号：91310115MA1K4X928U", sizeMB: 0.03, createdAt: now.addingTimeInterval(-3 * d), ttlHours: nil, expiresAt: nil, pinned: true, originDevice: "iPhone"),
            DropItem(type: .file, title: "旧版演示录屏_raw.mp4", content: "到期临时大文件", fileExt: "MP4", sizeMB: 68.5, createdAt: now.addingTimeInterval(-5 * d), ttlHours: 24, expiresAt: now.addingTimeInterval(-2 * d), pinned: false, originDevice: "PC")
        ]
        save()
    }
}
