import Foundation
import UIKit
import Vision

// MARK: - On-Device Free Apple Vision Smart Image Analyzer (Zero Cloud Cost, 100% Offline)
enum SmartImageAnalyzer {
    struct AnalysisResult {
        let smartTitle: String
        let extractedText: String
        let previewBase64: String?
    }

    static func analyze(imageData: Data, createdAt: Date = Date()) async -> AnalysisResult {
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        let fallbackTitle = "图片 · \(timeFormatter.string(from: createdAt))"

        guard let uiImage = UIImage(data: imageData) else {
            return AnalysisResult(smartTitle: fallbackTitle, extractedText: "本地存入图片", previewBase64: nil)
        }

        let previewB64 = makeThumbnailBase64(from: uiImage, maxDimension: 180)
        guard let cgImage = uiImage.cgImage else {
            return AnalysisResult(smartTitle: fallbackTitle, extractedText: "本地存入图片", previewBase64: previewB64)
        }

        return await Task.detached(priority: .userInitiated) { () -> AnalysisResult in
            var recognizedLines: [String] = []

            let textReq = VNRecognizeTextRequest { req, _ in
                guard let obs = req.results as? [VNRecognizedTextObservation] else { return }
                for item in obs.prefix(14) {
                    if let top = item.topCandidates(1).first, top.confidence >= 0.45 {
                        let clean = top.string.trimmingCharacters(in: .whitespacesAndNewlines)
                        if clean.count >= 2 {
                            recognizedLines.append(clean)
                        }
                    }
                }
            }
            textReq.recognitionLevel = .accurate
            textReq.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            textReq.usesLanguageCorrection = true

            let classifyReq = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([textReq, classifyReq])

            // 1. If text/screenshot/receipt/pickup-code detected: build smart OCR title!
            if !recognizedLines.isEmpty {
                let joined = recognizedLines.joined(separator: "\n")
                if let r = joined.range(of: #"\d-\d-\d{3,4}"#, options: .regularExpression) {
                    let code = String(joined[r])
                    return AnalysisResult(
                        smartTitle: "图片取件码：\(code)",
                        extractedText: joined,
                        previewBase64: previewB64
                    )
                }
                if joined.contains("发票") {
                    return AnalysisResult(smartTitle: "票据图片 · 发票", extractedText: joined, previewBase64: previewB64)
                }
                // Pick first meaningful line (not just a status bar timestamp like "09:41")
                let meaningful = recognizedLines.first { line in
                    line.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) == nil &&
                    line.range(of: #"^\d{1,3}%$"#, options: .regularExpression) == nil &&
                    line.count >= 2
                } ?? recognizedLines[0]

                let clipped = meaningful.count > 16 ? String(meaningful.prefix(16)) + "…" : meaningful
                return AnalysisResult(
                    smartTitle: "识图 · \(clipped)",
                    extractedText: joined,
                    previewBase64: previewB64
                )
            }

            // 2. Otherwise inspect high-confidence scene category or fall back to clean neutral "图片 · HH:mm"
            if let observations = classifyReq.results {
                let categoryMap: [(keywords: [String], cn: String)] = [
                    (["document", "receipt", "handwriting", "text", "paper"], "文档照片"),
                    (["qr_code", "barcode"], "二维码图片"),
                    (["cat", "dog", "animal", "pet"], "宠物照片"),
                    (["food", "dish", "meal", "dessert", "beverage"], "美食照片"),
                    (["screenshot", "display", "monitor", "computer"], "屏幕照片"),
                    (["building", "architecture", "street", "city"], "建筑照片")
                ]
                for obs in observations.prefix(5) where obs.confidence >= 0.58 {
                    let id = obs.identifier.lowercased()
                    for entry in categoryMap {
                        if entry.keywords.contains(where: { id.contains($0) }) {
                            return AnalysisResult(
                                smartTitle: "\(entry.cn) · \(timeFormatter.string(from: createdAt))",
                                extractedText: "相册图片（可点击右上角自定义重命名）",
                                previewBase64: previewB64
                            )
                        }
                    }
                }
            }

            return AnalysisResult(
                smartTitle: fallbackTitle,
                extractedText: "相册图片（可点击右上角自定义重命名）",
                previewBase64: previewB64
            )
        }.value
    }

    static func makeThumbnailBase64(from image: UIImage, maxDimension: CGFloat) -> String? {
        let size = image.size
        guard size.width > 0 && size.height > 0 else { return nil }
        let ratio = min(maxDimension / size.width, maxDimension / size.height, 1.0)
        let targetSize = CGSize(width: max(1, round(size.width * ratio)), height: max(1, round(size.height * ratio)))
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let thumb = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        guard let jpg = thumb.jpegData(compressionQuality: 0.68) else { return nil }
        return jpg.base64EncodedString()
    }
}

// MARK: - Wire DTOs for Cross-Device Sync (Shared between iOS, Windows PC & Cloudflare Worker)
struct RemoteSyncItemDTO: Codable {
    var id: String
    var type: String
    var title: String
    var content: String
    var domain: String?
    var fileExt: String?
    var originalFileName: String?
    var sizeMB: Double
    var createdAtMs: Int64
    var ttlHours: Double?
    var expiresAtMs: Int64?
    var pinned: Bool
    var topped: Bool
    var sha256: String?
    var hasBlob: Bool
    var previewBase64: String?
    var originDevice: String?
    var updatedAtMs: Int64
}

struct VaultPullResponseDTO: Codable {
    var ok: Bool
    var items: [RemoteSyncItemDTO]
    var deletedIds: [String]?
}

struct DeleteRequestDTO: Codable {
    var id: String
    var deletedAtMs: Int64
}

enum SyncTransport {
    static func normalizedEndpoint(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "" }
        if !s.lowercased().hasPrefix("http://") && !s.lowercased().hasPrefix("https://") {
            s = "http://" + s
        }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    static func fetchVault(endpoint: String, vaultId: String) async throws -> VaultPullResponseDTO {
        guard let url = URL(string: "\(endpoint)/api/v1/vault") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        req.setValue(vaultId, forHTTPHeaderField: "X-Vault-Id")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(VaultPullResponseDTO.self, from: data)
    }

    static func pushItemMetadata(endpoint: String, vaultId: String, dto: RemoteSyncItemDTO) async throws {
        guard let url = URL(string: "\(endpoint)/api/v1/vault/upsert") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(vaultId, forHTTPHeaderField: "X-Vault-Id")
        req.httpBody = try JSONEncoder().encode(dto)
        let (_, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    static func pushDelete(endpoint: String, vaultId: String, id: UUID) async {
        guard let url = URL(string: "\(endpoint)/api/v1/vault/delete") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 8
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(vaultId, forHTTPHeaderField: "X-Vault-Id")
        let payload = DeleteRequestDTO(id: id.uuidString.lowercased(), deletedAtMs: Int64(Date().timeIntervalSince1970 * 1000))
        req.httpBody = try? JSONEncoder().encode(payload)
        _ = try? await URLSession.shared.data(for: req)
    }

    static func blobExists(endpoint: String, vaultId: String, sha256: String) async -> Bool {
        guard let url = URL(string: "\(endpoint)/api/v1/blobs/\(sha256)") else { return false }
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        req.timeoutInterval = 6
        req.setValue(vaultId, forHTTPHeaderField: "X-Vault-Id")
        if let (_, resp) = try? await URLSession.shared.data(for: req),
           let http = resp as? HTTPURLResponse {
            return http.statusCode == 200
        }
        return false
    }

    static func uploadBlob(endpoint: String, vaultId: String, sha256: String, data: Data) async throws {
        // SHA-256 Deduplication: skip network upload if identical hash already resides on PC/Cloud!
        if await blobExists(endpoint: endpoint, vaultId: vaultId, sha256: sha256) {
            return
        }
        guard let url = URL(string: "\(endpoint)/api/v1/blobs/\(sha256)") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "PUT"
        req.timeoutInterval = 120
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.setValue(vaultId, forHTTPHeaderField: "X-Vault-Id")
        let (_, resp) = try await URLSession.shared.upload(for: req, from: data)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    static func downloadAndVerifyBlob(endpoint: String, vaultId: String, expectedSha256: String) async throws -> Data {
        guard let url = URL(string: "\(endpoint)/api/v1/blobs/\(expectedSha256)") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 120
        req.setValue(vaultId, forHTTPHeaderField: "X-Vault-Id")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let actualHash = CryptoHasher.sha256Hex(of: data)
        guard actualHash.lowercased() == expectedSha256.lowercased() else {
            throw NSError(domain: "FluxDropSync", code: -99, userInfo: [NSLocalizedDescriptionKey: "SHA-256 哈希校验不一致，已拦截损坏文件"])
        }
        return data
    }
}
