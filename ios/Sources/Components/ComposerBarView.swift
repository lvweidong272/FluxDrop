import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ComposerBarView: View {
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    let onOpenComposeSheet: (String) -> Void

    @State private var quickText: String = ""
    @State private var fileImporterPresented = false
    @State private var selectedPhotoItem: PhotosPickerItem?

    private var trimmedInput: String {
        quickText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var liveDetectedType: DropItemType? {
        guard !trimmedInput.isEmpty else { return nil }
        return DropClassifier.classify(text: trimmedInput, ttl: .days7).type
    }

    var body: some View {
        HStack(spacing: 9) {
            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                Image(systemName: "photo")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 42, height: 42)
                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(palette.border, lineWidth: 1))
            }

            Button {
                Haptics.light()
                fileImporterPresented = true
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 42, height: 42)
                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(palette.border, lineWidth: 1))
            }

            HStack(spacing: 6) {
                TextField("输入文字、链接或取件码，自动归类…", text: $quickText)
                    .font(.system(size: 15.5))
                    .foregroundStyle(palette.textPrimary)
                    .submitLabel(.send)
                    .onSubmit {
                        submitAutoClassified()
                    }

                if let detected = liveDetectedType {
                    Text(detected.label)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(chipColor(for: detected))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(chipColor(for: detected).opacity(0.16), in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.leading, 13)
            .padding(.trailing, 8)
            .frame(height: 44)
            .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(palette.border, lineWidth: 1))

            Button {
                submitAutoClassified()
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(palette.accentGradient, in: Circle())
                    .opacity(trimmedInput.isEmpty ? 0.42 : 1.0)
            }
            .disabled(trimmedInput.isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(palette.border).frame(height: 1)
        }
        .animation(.easeOut(duration: 0.18), value: liveDetectedType)
        .fileImporter(isPresented: $fileImporterPresented, allowedContentTypes: [.item], allowsMultipleSelection: false) { res in
            if case .success(let urls) = res, let url = urls.first {
                store.importFile(from: url)
            }
        }
        .onChange(of: selectedPhotoItem) { _, newValue in
            guard let item = newValue else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    store.importImage(data: data)
                }
                selectedPhotoItem = nil
            }
        }
    }

    private func submitAutoClassified() {
        guard !trimmedInput.isEmpty else { return }
        let detected = DropClassifier.classify(text: trimmedInput, ttl: .days7).type
        let smartTTL: TTLPreset = detected == .code ? .hours24 : store.defaultTTL
        store.addText(trimmedInput, ttl: smartTTL)
        quickText = ""
    }

    private func chipColor(for type: DropItemType) -> Color {
        switch type {
        case .link: return palette.linkFG
        case .code: return palette.codeFG
        default: return palette.docFG
        }
    }
}
