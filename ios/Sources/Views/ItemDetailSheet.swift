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
    @State private var customImageTitle: String = ""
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
            palette.surface.ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Button("取消") { dismiss() }
                        .font(.system(size: 16.5))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text("存入闪存舱")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button {
                        store.addText(draftText, ttl: isPermanent ? .forever : selectedTTL)
                        dismiss()
                    } label: {
                        Text("发送")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 7.5)
                            .background(palette.accentGradient, in: Capsule())
                    }
                    .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                VStack(alignment: .trailing, spacing: 8) {
                    TextEditor(text: $draftText)
                        .scrollContentBackground(.hidden)
                        .font(.system(size: 17))
                        .foregroundStyle(palette.textPrimary)
                        .frame(height: 118)

                    HStack {
                        Text(autoRecognitionHint)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(palette.accent)
                        Spacer()
                        Text("\(min(500, draftText.count))/500")
                            .font(.system(size: 13))
                            .monospacedDigit()
                            .foregroundStyle(palette.textTertiary)
                    }
                }
                .padding(14)
                .background(palette.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.border, lineWidth: 1))

                TextField("可选：为即将上传的图片指定自定义名称（留空则自动识别）", text: $customImageTitle)
                    .font(.system(size: 14.5))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(palette.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(palette.border, lineWidth: 1))

                HStack(spacing: 12) {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        quickTile(title: "上传图片（智能识图）", symbol: "photo", bg: palette.docTileBG, fg: palette.docFG)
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
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text(isPermanent ? "永久保存" : selectedTTL.shortLabel)
                                .font(.system(size: 15.5))
                                .foregroundStyle(palette.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.textTertiary)
                        }
                        .padding(15)
                    }

                    Divider().overlay(palette.border)

                    Toggle(isOn: $isPermanent) {
                        Text("重要内容（永久保存）")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .tint(palette.accent)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                }
                .background(palette.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.border, lineWidth: 1))

                Spacer()
            }
            .padding(.top, 28)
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
                    let chosenName = customImageTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.importImage(
                        data: data,
                        customName: chosenName.isEmpty ? nil : chosenName,
                        ttl: isPermanent ? .forever : selectedTTL
                    )
                    dismiss()
                }
            }
        }
    }

    private func quickTile(title: String, symbol: String, bg: LinearGradient, fg: Color) -> some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(bg)
                    .frame(width: 46, height: 46)
                Image(systemName: symbol)
                    .symbolRenderingMode(.monochrome)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(fg)
            }
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(palette.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.border, lineWidth: 1))
    }
}
