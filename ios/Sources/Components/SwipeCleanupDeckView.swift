import SwiftUI
import UIKit

struct SwipeCleanupDeckView: View {
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    @Environment(\.dismiss) private var dismiss

    @State private var skippedIDs: Set<UUID> = []
    @State private var topDrag: CGSize = .zero

    private var queue: [DropItem] {
        store.cleanableItems.filter { !skippedIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("卡片栈整理")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Text("左右滑动或点击下方按钮快速整理")
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(palette.surfaceSubtle, in: Circle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)

                ZStack {
                    if queue.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.shield.fill")
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 36))
                                .foregroundStyle(palette.codeFG)
                            Text("暂存卡片已全部整理")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                            Button("完成返回") { dismiss() }
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 10)
                                .background(palette.accentGradient, in: Capsule())
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    } else {
                        let topFour = Array(queue.prefix(4))
                        ForEach(Array(topFour.indices.reversed()), id: \.self) { index in
                            fannedCard(item: topFour[index], index: index)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.trailing, 14)
                .padding(.bottom, 24)
            }
        }
        .presentationCornerRadius(30)
        .presentationDragIndicator(.visible)
    }

    private func fannedCard(item: DropItem, index: Int) -> some View {
        let isTop = index == 0
        let drag = isTop ? topDrag : .zero

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.saveFG)
                    Text(item.lifeLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(palette.surfaceSubtle, in: Capsule())

                Spacer()

                Image(systemName: "ellipsis")
                    .foregroundStyle(palette.textTertiary)
            }

            // Content Preview Area
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.surfaceSubtle)
                if item.type == .image, let url = store.localURL(for: item), let img = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: item.type.sfSymbol)
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 28))
                            .foregroundStyle(palette.accent)
                        Text(item.content)
                            .font(.system(size: 14))
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(4)
                            .padding(.horizontal, 16)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 190)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text(item.timeDisplay)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textTertiary)
            }

            Spacer(minLength: 0)

            // 3 Tactile Vector Action Buttons
            HStack(spacing: 10) {
                stackButton(title: "稍后", symbol: "arrow.uturn.backward", bg: AnyShapeStyle(palette.surfaceSubtle), fg: palette.textSecondary) {
                    skippedIDs.insert(item.id)
                }
                stackButton(title: "永久保存", symbol: "bookmark", bg: AnyShapeStyle(palette.saveBlockGradient), fg: .white) {
                    store.togglePin(id: item.id)
                }
                stackButton(title: "删除", symbol: "trash.fill", bg: AnyShapeStyle(palette.deleteBlockGradient), fg: .white) {
                    store.delete(id: item.id)
                }
            }
        }
        .padding(18)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.border, lineWidth: 1))
        .shadow(color: Color.black.opacity(palette.isDark ? 0.35 : 0.08), radius: 18, y: 8)
        .scaleEffect(1 - CGFloat(index) * 0.035)
        .rotationEffect(.degrees(isTop ? Double(drag.width * 0.06) : Double(index) * 2.4), anchor: .bottomTrailing)
        .offset(x: drag.width + CGFloat(index) * 10, y: drag.height * 0.4 + CGFloat(index) * 6)
        .gesture(
            DragGesture()
                .onChanged { val in
                    guard isTop else { return }
                    topDrag = val.translation
                }
                .onEnded { val in
                    guard isTop else { return }
                    let dx = val.translation.width
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        topDrag = .zero
                        if dx > 90 {
                            store.togglePin(id: item.id)
                        } else if dx < -90 {
                            store.delete(id: item.id)
                        }
                    }
                },
            including: isTop ? .all : .none
        )
    }

    private func stackButton(title: String, symbol: String, bg: AnyShapeStyle, fg: Color, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                action()
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(bg, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
    }
}
