import SwiftUI

struct SpaceDashboardSheet: View {
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPeriod = "30天"
    @State private var animatedUsage: CGFloat = 0

    private let periods = ["7天", "30天", "90天"]

    private var targetUsage: CGFloat {
        let base: CGFloat = selectedPeriod == "7天" ? 0.48 : (selectedPeriod == "30天" ? 0.72 : 0.81)
        return store.expiredItems.isEmpty ? max(0.24, base - 0.24) : base
    }

    var body: some View {
        ZStack {
            palette.surface.ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Text("空间数据看板")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(periods, id: \.self) { p in
                            let active = selectedPeriod == p
                            Button {
                                Haptics.light()
                                selectedPeriod = p
                                triggerCountUp()
                            } label: {
                                Text(p)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(active ? .white : palette.textSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background {
                                        if active {
                                            Capsule().fill(palette.accentGradient)
                                        }
                                    }
                            }
                        }
                    }
                    .padding(3)
                    .background(palette.background, in: Capsule())
                }

                // Violet-Cyan Donut Ring + Capacity Telemetry
                HStack(spacing: 22) {
                    ZStack {
                        Circle()
                            .stroke(palette.background, lineWidth: 12)
                            .frame(width: 122, height: 122)

                        Circle()
                            .trim(from: 0, to: animatedUsage)
                            .stroke(palette.ringGradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 122, height: 122)

                        VStack(spacing: 2) {
                            Text("\(Int(round(animatedUsage * 100)))%")
                                .font(.system(size: 29, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .foregroundStyle(palette.textPrimary)
                            Text("空间使用")
                                .font(.system(size: 12.5))
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    VStack(spacing: 11) {
                        capRow(dot: Color(hex: 0xA855F7), label: "总容量", value: "1.0 GB")
                        capRow(dot: Color(hex: 0x38BDF8), label: "已用", value: "\(Int(round(animatedUsage * 1000))) MB")
                        capRow(dot: Color(hex: 0x64748B), label: "可用", value: "\(1000 - Int(round(animatedUsage * 1000))) MB")
                    }
                }

                // Category Progress Bars
                VStack(alignment: .leading, spacing: 11) {
                    Text("内容分类")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)

                    categoryBar(symbol: "doc.text", color: palette.docFG, title: "文本", ratio: 0.28)
                    categoryBar(symbol: "link", color: palette.linkFG, title: "链接", ratio: 0.32)
                    categoryBar(symbol: "photo", color: palette.docFG, title: "图片", ratio: 0.26)
                    categoryBar(symbol: "folder", color: palette.fileFG, title: "文件", ratio: 0.14)
                }
                .padding(15)
                .background(palette.background.opacity(palette.isDark ? 0.65 : 0.75), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.border, lineWidth: 1))

                Button {
                    store.purgeExpired()
                    triggerCountUp()
                } label: {
                    Label(
                        store.expiredItems.isEmpty ? "空间整洁 · 无过期内容" : "一键清理（\(store.expiredItems.count) 项已过期）",
                        systemImage: "trash.fill"
                    )
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                Spacer(minLength: 4)

                VStack(spacing: 2) {
                    Text("by KevinStudio")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text("等待上架 iOS · 后续会适配 Android、HarmonyOS")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.textTertiary)
                }
            }
            .padding(.top, 30)
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .presentationDetents([.height(550), .large])
        .presentationCornerRadius(30)
        .presentationDragIndicator(.visible)
        .onAppear { triggerCountUp() }
    }

    private func triggerCountUp() {
        animatedUsage = 0
        withAnimation(.easeOut(duration: 0.85)) {
            animatedUsage = targetUsage
        }
    }

    private func capRow(dot: Color, label: String, value: String) -> some View {
        HStack {
            Circle().fill(dot).frame(width: 8, height: 8)
            Text(label).font(.system(size: 14)).foregroundStyle(palette.textSecondary)
            Spacer()
            Text(value).font(.system(size: 14.5, weight: .bold, design: .monospaced)).foregroundStyle(palette.textPrimary)
        }
    }

    private func categoryBar(symbol: String, color: Color, title: String, ratio: CGFloat) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 24, height: 24)
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(palette.textPrimary)
                .frame(width: 38, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.gray.opacity(0.2))
                    Capsule().fill(palette.accentGradient)
                        .frame(width: geo.size.width * (animatedUsage > 0 ? ratio : 0))
                }
            }
            .frame(height: 6)
            Text("\(Int(round(ratio * 100)))%")
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 38, alignment: .trailing)
        }
    }
}
