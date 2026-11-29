import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ComposeSheetView: View {
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    @State var draftText: String
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTTL: TTLPreset = .days7
    @State private var isPermanent = false
    @State private var fileImporterPresented = false
    @State private var selectedPhoto: PhotosPickerItem?

    private var autoRecognitionHint: String {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "智能识别：输入后自动归类"
        }
        return "已自动识别为：\(DropClassifier.classify(text: trimmed, ttl: .days7).type.label)"
    }
    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Button("取消") { dismiss() }
                        .font(.system(size: 15))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text("发送闪存")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button {
                        store.addText(draftText, ttl: isPermanent ? .forever : selectedTTL)
                        dismiss()
                    } label: {
                        Text("发送")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(palette.accentGradient, in: Capsule())
                    }
                    .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                VStack(alignment: .trailing, spacing: 6) {
                    TextEditor(text: $draftText)
                        .scrollContentBackground(.hidden)
                        .font(.system(size: 15))
                        .foregroundStyle(palette.textPrimary)
                        .frame(height: 110)

                    HStack {
                        Text(autoRecognitionHint)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.accent)
                        Spacer()
                        Text("\(min(200, draftText.count))/200")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(palette.textTertiary)
                    }
                }
                .padding(12)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.border, lineWidth: 1))

                HStack(spacing: 10) {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        quickTile(title: "上传图片", symbol: "photo", bg: palette.docTileBG, fg: palette.docFG)
                    }
                    Button { fileImporterPresented = true } label: {
                        quickTile(title: "上传文件", symbol: "folder", bg: palette.fileTileBG, fg: palette.fileFG)
                    }
                }

                VStack(spacing: 0) {
                    Menu {
                        Button("1天") { selectedTTL = .hours24 }
                        Button("7天") { selectedTTL = .days7 }
                        Button("30天") { selectedTTL = .days30 }
                    } label: {
                        HStack {
                            Text("保质期")
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text(isPermanent ? "永久保存" : selectedTTL.shortLabel)
                                .font(.system(size: 14))
                                .foregroundStyle(palette.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.textTertiary)
                        }
                        .padding(14)
                    }

                    Divider().overlay(palette.border)

                    Toggle(isOn: $isPermanent) {
                        Text("重要内容（永久保存）")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .tint(palette.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.border, lineWidth: 1))

                Spacer()
            }
            .padding(.top, 26)
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .presentationCornerRadius(30)
        .presentationDragIndicator(.visible)
        .fileImporter(isPresented: $fileImporterPresented, allowedContentTypes: [.item], allowsMultipleSelection: false) { res in
            if case .success(let urls) = res, let url = urls.first {
                store.importFile(from: url, ttl: isPermanent ? .forever : selectedTTL)
                dismiss()
            }
        }
        .onChange(of: selectedPhoto) { _, newValue in
            guard let item = newValue else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    store.importImage(data: data, ttl: isPermanent ? .forever : selectedTTL)
                    dismiss()
                }
            }
        }
    }

    private func quickTile(title: String, symbol: String, bg: LinearGradient, fg: Color) -> some View {
        VStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(bg)
                    .frame(width: 42, height: 42)
                Image(systemName: symbol)
                    .symbolRenderingMode(.monochrome)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(fg)
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.border, lineWidth: 1))
    }
}

struct ItemDetailSheet: View {
    let item: DropItem
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Text("\(item.timeDisplay) · \(item.lifeLabel)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(palette.surfaceSubtle, in: Circle())
                    }
                }

                Text(item.content)
                    .font(.system(size: 15))
                    .foregroundStyle(palette.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                HStack(spacing: 10) {
                    Button {
                        store.copyToClipboard(item.content)
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }

                    Button {
                        store.togglePin(id: item.id)
                    } label: {
                        Label(item.pinned ? "取消保存" : "永久保存", systemImage: "archivebox.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(palette.saveBlockGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }

                    Button {
                        store.delete(id: item.id)
                        dismiss()
                    } label: {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 44)
                            .background(palette.deleteBlockGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                }
                Spacer()
            }
            .padding(20)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
