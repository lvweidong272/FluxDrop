import SwiftUI

struct OnboardingView: View {
    let palette: FluxPalette
    let onFinish: () -> Void

    @State private var currentPage: Int = 0
    @State private var pulse = false
    @State private var swipeOffset: CGFloat = 0

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            Circle()
                .fill(palette.accent.opacity(palette.isDark ? 0.22 : 0.14))
                .frame(width: 260, height: 260)
                .blur(radius: 44)
                .offset(y: -150)

            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 8) {
                        Image("AppLogo")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 26, height: 26)
                            .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                        Text("闪存舱 · FluxDrop")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    Button {
                        Haptics.light()
                        onFinish()
                    } label: {
                        Text("跳过")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 6)
                            .background(palette.surfaceSubtle, in: Capsule())
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)

                TabView(selection: $currentPage) {
                    slideAutoClassify
                        .tag(0)
                    slideAutoTTL
                        .tag(1)
                    slideGestures
                        .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                VStack(spacing: 18) {
                    HStack(spacing: 7) {
                        ForEach(0..<3, id: \.self) { idx in
                            Capsule()
                                .fill(idx == currentPage ? AnyShapeStyle(palette.accentGradient) : AnyShapeStyle(palette.textTertiary.opacity(0.35)))
                                .frame(width: idx == currentPage ? 22 : 7, height: 7)
                                .animation(.spring(response: 0.3, dampingFraction: 0.84), value: currentPage)
                        }
                    }

                    Button {
                        Haptics.medium()
                        if currentPage < 2 {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                                currentPage += 1
                            }
                        } else {
                            onFinish()
                        }
                    } label: {
                        Text(currentPage == 2 ? "开始使用闪存舱" : "下一步")
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: palette.accent.opacity(0.42), radius: 14, y: 6)
                    }

                    VStack(spacing: 2) {
                        Text("by KevinStudio")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                        Text("等待上架 iOS · 后续会适配 Android、HarmonyOS")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.textTertiary)
                    }
                    .padding(.top, -4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 22)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
            startGestureLoop()
        }
    }

    private var slideAutoClassify: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(palette.surface)
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(palette.border, lineWidth: 1))
                    .frame(height: 228)

                VStack(spacing: 20) {
                    HStack {
                        Text("取件码 5827 / https://...")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Image(systemName: "arrow.up")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(palette.accentGradient, in: Circle())
                    }
                    .padding(.horizontal, 12)
                    .frame(width: 220, height: 38)
                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .scaleEffect(pulse ? 1.02 : 0.98)

                    HStack(spacing: 16) {
                        badgeTile("链接", symbol: "link", fg: palette.linkFG)
                        badgeTile("取件码", symbol: "checkmark.shield", fg: palette.codeFG)
                        badgeTile("图片/文件", symbol: "folder", fg: palette.fileFG)
                    }
                    .offset(y: pulse ? -4 : 3)
                }
            }
            .padding(.bottom, 10)

            stepPill("STEP 01 · 智能归类")
            Text("随手一发，自动归类")
                .font(.system(size: 23, weight: .heavy))
                .foregroundStyle(palette.textPrimary)
            Text("无需手动选择类型。无论是文字、网页链接、取件码还是图片文件，发进来即刻自动识别整理。")
                .font(.system(size: 13.5))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 12)
        }
        .padding(.horizontal, 24)
    }

    private var slideAutoTTL: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(palette.surface)
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(palette.border, lineWidth: 1))
                    .frame(height: 228)

                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.shield")
                            .foregroundStyle(palette.codeFG)
                            .frame(width: 36, height: 36)
                            .background(palette.codeFG.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("取件码：5827").font(.system(size: 12.5, weight: .bold)).foregroundStyle(palette.textPrimary)
                                Spacer()
                                Text("默认 7 天清理").font(.system(size: 10.5)).foregroundStyle(palette.textSecondary)
                            }
                            GeometryReader { g in
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(palette.accentGradient)
                                    .frame(width: g.size.width * (pulse ? 0.25 : 0.92), height: 4)
                            }
                            .frame(height: 4)
                        }
                    }
                    .padding(11)
                    .frame(width: 244)
                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                    HStack(spacing: 10) {
                        Image(systemName: "bookmark")
                            .foregroundStyle(palette.saveFG)
                            .frame(width: 36, height: 36)
                            .background(palette.saveFG.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text("项目方案.pdf").font(.system(size: 12.5, weight: .bold)).foregroundStyle(palette.textPrimary)
                                Spacer()
                                Text("永久保存").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(palette.saveFG)
                            }
                            Text("重要资料长期锁定，永不误删")
                                .font(.system(size: 10.5))
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                    .padding(11)
                    .frame(width: 244)
                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(palette.saveFG.opacity(0.35), lineWidth: 1))
                }
            }
            .padding(.bottom, 10)

            stepPill("STEP 02 · 自动清淤")
            Text("自带保质期，告别堆积")
                .font(.system(size: 23, weight: .heavy))
                .foregroundStyle(palette.textPrimary)
            Text("临时内容默认 7 天到期自动清理；真正重要的资料设为「永久保存」，让空间始终清爽轻盈。")
                .font(.system(size: 13.5))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 12)
        }
        .padding(.horizontal, 24)
    }

    private var slideGestures: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(palette.surface)
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(palette.border, lineWidth: 1))
                    .frame(height: 228)

                VStack(spacing: 18) {
                    ZStack {
                        if swipeOffset > 0.5 {
                            HStack(spacing: 4) {
                                Image(systemName: "bookmark").font(.system(size: 12, weight: .bold))
                                Text("永久保存").font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.leading, 13)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .background(palette.saveBlockGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .padding(1.5)
                        } else if swipeOffset < -0.5 {
                            HStack(spacing: 4) {
                                Text("删除").font(.system(size: 11, weight: .bold))
                                Image(systemName: "trash").font(.system(size: 12, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.trailing, 13)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                            .background(palette.deleteBlockGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .padding(1.5)
                        }

                        HStack(spacing: 10) {
                            Image(systemName: "doc.text")
                                .foregroundStyle(palette.docFG)
                                .frame(width: 34, height: 34)
                                .background(palette.docFG.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 5) {
                                    HStack(spacing: 2) {
                                        Image(systemName: "arrow.up").font(.system(size: 8.5, weight: .bold))
                                        Text("置顶").font(.system(size: 9.5, weight: .bold))
                                    }
                                    .foregroundStyle(palette.linkFG)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(palette.linkFG.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))
                                    Text("会议纪要").font(.system(size: 12.5, weight: .bold)).foregroundStyle(palette.textPrimary)
                                }
                                Text("左右滑动 · 长按置顶/拖拽")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(palette.border, lineWidth: 1))
                        .offset(x: swipeOffset)
                    }
                    .frame(width: 244, height: 60)
                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack(spacing: 6) {
                        miniHintPill("右滑永久保存")
                        miniHintPill("左滑过半秒删")
                        miniHintPill("长按置顶/拖拽")
                    }
                }
            }
            .padding(.bottom, 10)

            stepPill("STEP 03 · 直觉交互")
            Text("丝滑手势，一触即达")
                .font(.system(size: 23, weight: .heavy))
                .foregroundStyle(palette.textPrimary)
            Text("右滑直接永久保存，左滑过半顺滑删除；长按松手即可置顶，长按上下移动自由拖拽排序。")
                .font(.system(size: 13.5))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 12)
        }
        .padding(.horizontal, 24)
    }

    private func badgeTile(_ title: String, symbol: String, fg: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(fg)
                .frame(width: 44, height: 44)
                .background(fg.opacity(0.14), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
        }
    }

    private func stepPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(palette.accent)
            .padding(.horizontal, 11)
            .padding(.vertical, 4)
            .background(palette.accent.opacity(0.14), in: Capsule())
    }

    private func miniHintPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, 8.5)
            .padding(.vertical, 4)
            .background(palette.surfaceSubtle, in: Capsule())
    }

    private func startGestureLoop() {
        Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 900_000_000)
                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { swipeOffset = 68 }
                try? await Task.sleep(nanoseconds: 900_000_000)
                withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) { swipeOffset = 0 }
                try? await Task.sleep(nanoseconds: 550_000_000)
                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { swipeOffset = -66 }
                try? await Task.sleep(nanoseconds: 900_000_000)
                withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) { swipeOffset = 0 }
            }
        }
    }
}
