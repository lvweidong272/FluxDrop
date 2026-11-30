import SwiftUI

struct SyncSettingsSheet: View {
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    @Environment(\.dismiss) private var dismiss

    @State private var draftKey: String = ""
    @State private var draftEndpoint: String = ""

    var body: some View {
        ZStack {
            palette.surface.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("跨端互传 · 配对密钥")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Text("手机与电脑输入相同密钥，自动接力文字与文件")
                            .font(.system(size: 14))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(palette.background, in: Circle())
                    }
                }

                // Live Connection Status Pill
                HStack(spacing: 8) {
                    Circle()
                        .fill(store.syncConnected ? Color(hex: 0x10B981) : Color(hex: 0xF59E0B))
                        .frame(width: 9, height: 9)
                    Text(store.lastSyncStatusText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(palette.background.opacity(palette.isDark ? 0.65 : 0.8), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                // Secret Sync Key Field
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("专属同步密钥（Sync Key）")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Button {
                            Haptics.light()
                            draftKey = store.generateRandomSyncKey()
                        } label: {
                            Label("随机生成", systemImage: "sparkles")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(palette.accent)
                        }
                    }

                    TextField("例如：KEVIN-8899 或 FD-8K2M-9P4X", text: $draftKey)
                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(palette.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(palette.border, lineWidth: 1))
                }

                // Sync Endpoint (PC LAN Hub or Free Cloudflare Worker URL)
                VStack(alignment: .leading, spacing: 8) {
                    Text("同步节点地址（PC 桌面端地址或免费云地址）")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)

                    TextField("http://192.168.1.8:5178", text: $draftEndpoint)
                        .font(.system(size: 15, design: .monospaced))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 46)
                        .background(palette.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(palette.border, lineWidth: 1))
                }

                // Smart Tiered Sync Explanation Box
                VStack(alignment: .leading, spacing: 7) {
                    Label("小于 2 MB 文字、取件码、小图：打开自动秒同步", systemImage: "bolt.horizontal.circle.fill")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                    Label("大于 2 MB 大文件：先同步卡片，SHA-256 哈希校验按需下载", systemImage: "checkmark.shield.fill")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.background.opacity(0.6), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                Button {
                    Haptics.medium()
                    store.syncKey = draftKey.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.syncEndpoint = draftEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
                    Task {
                        await store.syncNow(silent: false)
                    }
                } label: {
                    HStack(spacing: 8) {
                        if store.isSyncing {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 16, weight: .bold))
                        }
                        Text("保存密钥并立即同步")
                            .font(.system(size: 16.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                Spacer(minLength: 0)
            }
            .padding(.top, 28)
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .presentationDetents([.height(560), .large])
        .presentationCornerRadius(30)
        .presentationDragIndicator(.visible)
        .onAppear {
            draftKey = store.syncKey
            draftEndpoint = store.syncEndpoint
        }
    }
}
