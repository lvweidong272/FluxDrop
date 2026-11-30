import SwiftUI
import UIKit

struct DropCardView: View {
    let item: DropItem
    let palette: FluxPalette
    let thumbnailImage: UIImage?
    let isDownloading: Bool
    let onTap: () -> Void
    let onToggleTop: () -> Void
    let onTogglePin: () -> Void
    let onRename: () -> Void
    let onCopy: () -> Void
    let onDelete: () -> Void

    @State private var dragX: CGFloat = 0
    @State private var baseOffset: CGFloat = 0
    @State private var pastHalf = false
    /// 0 = undecided, 1 = horizontal card swipe, -1 = vertical list scroll (zero state updates!)
    @State private var gestureAxis: Int = 0

    private var tileStyle: (bg: Color, fg: Color, symbol: String) {
        if item.pinned {
            return (palette.isDark ? Color(hex: 0x2D2318) : Color(hex: 0xFEF5E4), palette.saveFG, "bookmark")
        }
        switch item.type {
        case .note:  return (palette.isDark ? Color(hex: 0x192440) : Color(hex: 0xE8F1FF), palette.docFG, "doc.text")
        case .link:  return (palette.isDark ? Color(hex: 0x15283A) : Color(hex: 0xE3F6FC), palette.linkFG, "link")
        case .code:  return (palette.isDark ? Color(hex: 0x132B28) : Color(hex: 0xE4F9EF), palette.codeFG, "checkmark.shield")
        case .file:  return (palette.isDark ? Color(hex: 0x221C3E) : Color(hex: 0xF0EBFF), palette.fileFG, "folder")
        case .image: return (palette.isDark ? Color(hex: 0x192440) : Color(hex: 0xE8F1FF), palette.docFG, "photo")
        }
    }

    var body: some View {
        GeometryReader { geo in
            let rowW = max(300, geo.size.width)

            ZStack {
                // Full-Bleed GPU Swipe Layers: Right Swipe = ONLY [永久保存], Left Swipe = ONLY [删除]
                if dragX > 0.5 {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) { dragX = 0; baseOffset = 0 }
                        onTogglePin()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bookmark")
                                .font(.system(size: 16, weight: .semibold))
                            Text(item.pinned ? "取消保存" : "永久保存")
                                .font(.system(size: 14.5, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.leading, 22)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .background(palette.saveBlockGradient)
                    }
                } else if dragX < -0.5 {
                    HStack {
                        Spacer()
                        Button {
                            triggerSmoothDelete(rowWidth: rowW)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "trash")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("删除")
                                    .font(.system(size: 14.5, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.trailing, 22)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.deleteBlockGradient)
                }

                // 100% Opaque Foreground Card with Enlarged Readable Typography
                HStack(spacing: 13) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(tileStyle.bg)
                            .frame(width: 50, height: 50)

                        if item.type == .image, let img = thumbnailImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 50, height: 50)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        } else {
                            Image(systemName: tileStyle.symbol)
                                .symbolRenderingMode(.monochrome)
                                .font(.system(size: 21, weight: .medium))
                                .foregroundStyle(tileStyle.fg)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            if item.topped {
                                HStack(spacing: 2.5) {
                                    Image(systemName: "arrow.up")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("置顶")
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .foregroundStyle(palette.linkFG)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(palette.linkFG.opacity(0.15), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                            Text(item.title)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                        }

                        HStack(spacing: 6) {
                            if item.isPendingLargeDownload {
                                HStack(spacing: 4) {
                                    if isDownloading {
                                        ProgressView().scaleEffect(0.65)
                                        Text("正在校验下载…")
                                    } else {
                                        Image(systemName: "icloud.and.arrow.down")
                                        Text("点击下载 · \(item.formattedSize)")
                                    }
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.accent)
                            } else if item.pinned {
                                Text("永久保存")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(palette.saveFG)
                            } else if item.lifeStatus == .expired {
                                HStack(spacing: 4) {
                                    Text("\(item.timeDisplay) ·").foregroundStyle(palette.textTertiary)
                                    Text("已过期").fontWeight(.semibold).foregroundStyle(Color(hex: 0xF43F5E))
                                }
                                .font(.system(size: 13.5))
                            } else {
                                Text("\(item.timeDisplay) · \(item.lifeLabel)")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 7) {
                        if (item.type == .file || item.type == .image) && !item.isPendingLargeDownload {
                            Text(item.formattedSize)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(palette.textTertiary)
                        }
                        Image(systemName: "equal")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textTertiary.opacity(0.75))
                            .frame(width: 26, height: 30)
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, 12)
                .padding(.vertical, 14)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).stroke(item.topped ? palette.linkFG.opacity(0.32) : palette.border, lineWidth: 1))
                .offset(x: dragX)
                .onTapGesture {
                    if dragX != 0 {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) { dragX = 0; baseOffset = 0 }
                    } else {
                        Haptics.light()
                        onTap()
                    }
                }
                .onLongPressGesture(minimumDuration: 0.30, maximumDistance: 8) {
                    Haptics.medium()
                    onToggleTop()
                }
                .contextMenu {
                    Button {
                        onRename()
                    } label: {
                        Label("自定义重命名", systemImage: "pencil")
                    }

                    Button {
                        onToggleTop()
                    } label: {
                        Label(item.topped ? "取消置顶" : "置顶到顶部", systemImage: "arrow.up")
                    }

                    Button {
                        onTogglePin()
                    } label: {
                        Label(item.pinned ? "取消永久保存" : "设为永久保存", systemImage: "bookmark")
                    }

                    Button {
                        onCopy()
                    } label: {
                        Label("复制内容", systemImage: "doc.on.doc")
                    }

                    Divider()

                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Label("删除此项", systemImage: "trash")
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 16)
                        .onChanged { val in
                            let dx = val.translation.width
                            let dy = val.translation.height
                            if gestureAxis == 0 {
                                gestureAxis = abs(dx) > abs(dy) * 1.15 ? 1 : -1
                            }
                            // Strictly ignore vertical scrolling so UIScrollView bounces cleanly at 120Hz!
                            guard gestureAxis == 1 else { return }

                            let raw = baseOffset + dx
                            let sign: CGFloat = raw < 0 ? -1 : 1
                            let absRaw = abs(raw)
                            let damped = (absRaw * rowW) / (rowW + 0.16 * absRaw)
                            let nextX = sign * min(rowW, damped)
                            let nowHalf = abs(nextX) >= rowW * 0.5
                            if nowHalf != pastHalf {
                                pastHalf = nowHalf
                                Haptics.rigid()
                            }
                            dragX = nextX
                        }
                        .onEnded { val in
                            defer { gestureAxis = 0 }
                            guard gestureAxis == 1 else { return }
                            let vx = val.predictedEndTranslation.width - val.translation.width
                            if dragX <= -rowW * 0.5 || (dragX < -78 && vx < -140) {
                                triggerSmoothDelete(rowWidth: rowW)
                            } else if dragX >= rowW * 0.5 || (dragX > 78 && vx > 140) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) {
                                    dragX = 0; baseOffset = 0; pastHalf = false
                                }
                                onTogglePin()
                            } else if dragX < -42 {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) {
                                    dragX = -92; baseOffset = -92; pastHalf = false
                                }
                            } else if dragX > 42 {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) {
                                    dragX = 104; baseOffset = 104; pastHalf = false
                                }
                            } else {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) {
                                    dragX = 0; baseOffset = 0; pastHalf = false
                                }
                            }
                        }
                )
            }
        }
        .frame(height: 80)
        .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
        .shadow(color: Color.black.opacity(palette.isDark ? 0.32 : 0.04), radius: 12, y: 4)
    }

    private func triggerSmoothDelete(rowWidth: CGFloat) {
        withAnimation(.easeOut(duration: 0.18)) {
            dragX = -rowWidth - 14
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) {
            onDelete()
        }
    }
}
