import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct SearchBarOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct ContentView: View {
    @StateObject private var store = DropStore()
    @AppStorage("fluxdrop_theme_v4") private var storedTheme: String = FluxThemeMode.darkCosmos.rawValue
    @AppStorage("fluxdrop_onboarded_v1") private var hasSeenOnboarding: Bool = false

    @State private var dashboardPresented = false
    @State private var cleanupPresented = false
    @State private var syncSheetPresented = false
    @State private var onboardingPresented = false
    @State private var composePrefill: IdentifiableString?
    @State private var pushedItem: DropItem?
    @State private var edgePopOffset: CGFloat = 0
    @State private var searchScrolledAway = false
    @State private var draggingItemID: UUID?
    @State private var pendingDownloadAlertItem: DropItem?
    @State private var renameTargetItem: DropItem?
    @State private var renameDraftText: String = ""

    private var themeMode: FluxThemeMode {
        FluxThemeMode(rawValue: storedTheme) ?? .darkCosmos
    }

    private var palette: FluxPalette {
        FluxPalette(mode: themeMode)
    }

    var body: some View {
        GeometryReader { screenGeo in
            let W = max(320, screenGeo.size.width)
            let popProgress: Double = pushedItem == nil ? 1.0 : min(1.0, max(0.0, Double(edgePopOffset / W)))

            ZStack {
                palette.background.ignoresSafeArea()

                // LAYER 1: ROOT PAGE (Moves at -1/3 Parallax Speed during Push & Edge-Swipe Back!)
                ZStack(alignment: .bottomTrailing) {
                    VStack(spacing: 0) {
                        // Header ("闪存舱 · FluxDrop" — Enlarged Flagship Typography)
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline, spacing: 7) {
                                    Text("闪存舱")
                                        .font(.system(size: 27, weight: .heavy))
                                        .foregroundStyle(palette.textPrimary)
                                    Text("FluxDrop")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(palette.accent)
                                }
                                HStack(spacing: 6) {
                                    Text("随手存 · 自动过期")
                                        .font(.system(size: 13.5))
                                        .foregroundStyle(palette.textSecondary)
                                    if store.isSyncConfigured {
                                        HStack(spacing: 4) {
                                            Circle()
                                                .fill(store.syncConnected ? Color(hex: 0x10B981) : Color(hex: 0xF59E0B))
                                                .frame(width: 6.5, height: 6.5)
                                            Text(store.syncConnected ? "跨端已连" : "待连接")
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundStyle(store.syncConnected ? Color(hex: 0x10B981) : palette.textTertiary)
                                        }
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(palette.surfaceSubtle, in: Capsule())
                                    }
                                }
                            }

                            Spacer(minLength: 6)

                            HStack(spacing: 7) {
                                navCircle(
                                    symbol: "arrow.triangle.2.circlepath",
                                    highlighted: store.syncConnected
                                ) {
                                    Haptics.light()
                                    syncSheetPresented = true
                                }
                                navCircle(symbol: "questionmark.circle") {
                                    Haptics.light()
                                    onboardingPresented = true
                                }
                                navCircle(symbol: "square.stack.3d.up") {
                                    Haptics.light()
                                    cleanupPresented = true
                                }
                                navCircle(symbol: "chart.bar") {
                                    Haptics.light()
                                    dashboardPresented = true
                                }
                                navCircle(symbol: themeMode == .darkCosmos ? "sun.max" : "moon") {
                                    Haptics.light()
                                    storedTheme = (themeMode == .darkCosmos ? FluxThemeMode.appleLight : FluxThemeMode.darkCosmos).rawValue
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 10)

                        // Pure 120Hz Native UIScrollView: ZERO competing DragGesture, ZERO mid-bounce scrollTo hijack!
                        ScrollViewReader { scrollProxy in
                            ScrollView {
                                LazyVStack(spacing: 12, pinnedViews: [.sectionHeaders]) {
                                    // Natural Scrollable Search Bar
                                    HStack(spacing: 9) {
                                        Image(systemName: "magnifyingglass")
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(palette.textTertiary)
                                        TextField("搜索文字、取件码、文件名…", text: $store.searchText)
                                            .font(.system(size: 16))
                                            .foregroundStyle(palette.textPrimary)
                                        if !store.searchText.isEmpty {
                                            Button {
                                                store.searchText = ""
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.system(size: 16))
                                                    .foregroundStyle(palette.textTertiary)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(height: 44)
                                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(palette.border, lineWidth: 1))
                                    .padding(.horizontal, 16)
                                    .id("topSearchAnchor")
                                    .background(
                                        GeometryReader { proxy in
                                            Color.clear.preference(
                                                key: SearchBarOffsetKey.self,
                                                value: proxy.frame(in: .named("feedScrollSpace")).minY
                                            )
                                        }
                                    )

                                    Section {
                                        ForEach(store.filteredItems) { item in
                                            DropCardView(
                                                item: item,
                                                palette: palette,
                                                thumbnailImage: store.previewImage(for: item),
                                                isDownloading: store.downloadingItemIDs.contains(item.id),
                                                onTap: {
                                                    if item.isPendingLargeDownload {
                                                        pendingDownloadAlertItem = item
                                                    } else {
                                                        edgePopOffset = W
                                                        pushedItem = item
                                                        withAnimation(.spring(response: 0.34, dampingFraction: 0.90)) {
                                                            edgePopOffset = 0
                                                        }
                                                    }
                                                },
                                                onToggleTop: { store.toggleTop(id: item.id) },
                                                onTogglePin: { store.togglePin(id: item.id) },
                                                onRename: {
                                                    renameDraftText = item.title
                                                    renameTargetItem = item
                                                },
                                                onCopy: { store.copyToClipboard(item.content) },
                                                onDelete: { store.delete(id: item.id) }
                                            )
                                            .padding(.horizontal, 16)
                                            .onDrag {
                                                draggingItemID = item.id
                                                return NSItemProvider(object: item.id.uuidString as NSString)
                                            }
                                            .onDrop(of: [.text], delegate: CardReorderDropDelegate(
                                                targetItem: item,
                                                draggingID: $draggingItemID,
                                                store: store
                                            ))
                                        }
                                    } header: {
                                        ScrollView(.horizontal, showsIndicators: false) {
                                            HStack(spacing: 8) {
                                                if searchScrolledAway {
                                                    Button {
                                                        Haptics.light()
                                                        withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) {
                                                            scrollProxy.scrollTo("topSearchAnchor", anchor: .top)
                                                        }
                                                    } label: {
                                                        Image(systemName: "magnifyingglass")
                                                            .font(.system(size: 14.5, weight: .semibold))
                                                            .foregroundStyle(palette.accent)
                                                            .frame(width: 36, height: 36)
                                                            .background(palette.surfaceSubtle, in: Circle())
                                                            .overlay(Circle().stroke(palette.border, lineWidth: 1))
                                                    }
                                                    .transition(.scale.combined(with: .opacity))
                                                }

                                                ForEach(DropFilter.allCases) { filter in
                                                    let active = store.activeFilter == filter
                                                    Button {
                                                        Haptics.light()
                                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                                            store.activeFilter = filter
                                                        }
                                                    } label: {
                                                        Text(filter.rawValue)
                                                            .font(.system(size: 14.5, weight: active ? .semibold : .medium))
                                                            .foregroundStyle(active ? .white : palette.textSecondary)
                                                            .padding(.horizontal, 15)
                                                            .padding(.vertical, 8)
                                                            .background {
                                                                if active {
                                                                    Capsule().fill(palette.accentGradient)
                                                                } else {
                                                                    Capsule().fill(palette.surfaceSubtle)
                                                                }
                                                            }
                                                            .overlay(Capsule().stroke(active ? Color.clear : palette.border, lineWidth: 1))
                                                    }
                                                }
                                            }
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 7)
                                        }
                                        .background(palette.background)
                                    }

                                    // Subtle KevinStudio Signature & Multi-Platform Roadmap Colophon
                                    VStack(spacing: 4) {
                                        Capsule()
                                            .fill(palette.border)
                                            .frame(width: 36, height: 1.5)
                                            .padding(.bottom, 6)
                                        Text("闪存舱 FluxDrop · by KevinStudio")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(palette.textSecondary.opacity(0.88))
                                        Text("等待上架 iOS · 后续会适配 Android、HarmonyOS")
                                            .font(.system(size: 12))
                                            .foregroundStyle(palette.textTertiary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 16)
                                }
                                .padding(.bottom, 124)
                            }
                            .coordinateSpace(name: "feedScrollSpace")
                            .onPreferenceChange(SearchBarOffsetKey.self) { minY in
                                let shouldShowSearchChip = minY < -40
                                if shouldShowSearchChip != searchScrolledAway {
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        searchScrolledAway = shouldShowSearchChip
                                    }
                                }
                            }
                            .scrollDismissesKeyboard(.interactively)
                        }
                    }
                    .safeAreaInset(edge: .bottom) {
                        ComposerBarView(store: store, palette: palette) { prefill in
                            composePrefill = IdentifiableString(value: prefill)
                        }
                    }

                    // Bottom 5-Second Undo Snackbar
                    if let pending = store.undoState {
                        HStack {
                            Image(systemName: "trash")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color(hex: 0xF87171))
                            Text("已删除「\(pending.item.title)」")
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                store.undoLastDelete()
                            } label: {
                                Text("撤销")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                        }
                        .padding(.leading, 15)
                        .padding(.trailing, 9)
                        .frame(height: 50)
                        .background(Color(hex: 0x1C2237), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 92)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // Floating "+" Squircle FAB with Rich Outer Drop-Shadow
                    Button {
                        Haptics.medium()
                        composePrefill = IdentifiableString(value: "")
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: palette.accent.opacity(0.48), radius: 14, y: 7)
                            .shadow(color: .black.opacity(palette.isDark ? 0.42 : 0.16), radius: 5, y: 3)
                    }
                    .padding(.trailing, 18)
                    .padding(.bottom, store.undoState != nil ? 148 : 88)
                    .animation(.easeOut(duration: 0.25), value: store.undoState != nil)
                }
                .offset(x: pushedItem != nil ? -CGFloat(1.0 - popProgress) * (W / 3.0) : 0)

                // LAYER 2: FLOATING TOAST PILL
                if let toast = store.activeToast {
                    VStack {
                        HStack(spacing: 8) {
                            Image(systemName: toast.sfSymbol)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(.white)
                            Text(toast.text)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color(hex: 0x090C16).opacity(0.94), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                        .shadow(color: .black.opacity(0.28), radius: 12, y: 5)
                        .padding(.top, 8)
                        Spacer()
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
                }

                // LAYER 3: LINEAR DIMMING SCRIM
                if pushedItem != nil {
                    Color.black
                        .opacity(0.42 * (1.0 - popProgress))
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                // LAYER 3: PUSHED REAL CONTENT DETAIL PAGE WITH LEFT-EDGE SWIPE BACK
                if let current = pushedItem {
                    let latest = store.items.first(where: { $0.id == current.id }) ?? current
                    PushedDetailPage(
                        item: latest,
                        store: store,
                        palette: palette,
                        onBack: {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.92)) {
                                edgePopOffset = W
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                                pushedItem = nil
                            }
                        }
                    )
                    .offset(x: edgePopOffset)
                    .shadow(color: .black.opacity(0.32), radius: 18, x: -8, y: 0)
                    .gesture(
                        DragGesture(minimumDistance: 8)
                            .onChanged { val in
                                guard val.startLocation.x <= 44, val.translation.width >= 0 else { return }
                                edgePopOffset = min(W, max(0, val.translation.width))
                            }
                            .onEnded { val in
                                guard val.startLocation.x <= 44 else { return }
                                let vx = val.predictedEndTranslation.width - val.translation.width
                                let progress = edgePopOffset / W
                                if (progress >= 0.36 && vx > -80) || (edgePopOffset > 20 && vx > 140) {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.92)) {
                                        edgePopOffset = W
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) {
                                        pushedItem = nil
                                    }
                                } else {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.92)) {
                                        edgePopOffset = 0
                                    }
                                }
                            }
                    )
                }
            }
        }
        .preferredColorScheme(themeMode.preferredColorScheme)
        .onAppear {
            if !hasSeenOnboarding {
                onboardingPresented = true
            }
        }
        .alert(
            "按需下载跨端大文件",
            isPresented: Binding(
                get: { pendingDownloadAlertItem != nil },
                set: { if !$0 { pendingDownloadAlertItem = nil } }
            ),
            presenting: pendingDownloadAlertItem
        ) { target in
            Button("立即下载并哈希校验") {
                Task { await store.downloadPendingLargeFile(id: target.id) }
                pendingDownloadAlertItem = nil
            }
            Button("查看卡片信息") {
                let chosen = target
                pendingDownloadAlertItem = nil
                edgePopOffset = UIScreen.main.bounds.width
                pushedItem = chosen
                withAnimation(.spring(response: 0.34, dampingFraction: 0.90)) {
                    edgePopOffset = 0
                }
            }
            Button("暂不下载", role: .cancel) {
                pendingDownloadAlertItem = nil
            }
        } message: { target in
            Text("「\(target.title)」大小为 \(target.formattedSize)（超过 2 MB 自动免流阈值）。下载后将自动比对 SHA-256 指纹确保文件零损坏。")
        }
        .alert(
            "自定义重命名",
            isPresented: Binding(
                get: { renameTargetItem != nil },
                set: { if !$0 { renameTargetItem = nil } }
            ),
            presenting: renameTargetItem
        ) { target in
            TextField("输入新名称", text: $renameDraftText)
            Button("保存名称") {
                store.renameItem(id: target.id, newTitle: renameDraftText)
                renameTargetItem = nil
            }
            Button("取消", role: .cancel) {
                renameTargetItem = nil
            }
        } message: { _ in
            Text("为这张图片或文件设置更好记的自定义标题，修改后将自动同步至其他设备。")
        }
        .fullScreenCover(isPresented: $onboardingPresented) {
            OnboardingView(palette: palette) {
                hasSeenOnboarding = true
                onboardingPresented = false
            }
            .preferredColorScheme(themeMode.preferredColorScheme)
        }
        .sheet(isPresented: $syncSheetPresented) {
            SyncSettingsSheet(store: store, palette: palette)
                .preferredColorScheme(themeMode.preferredColorScheme)
        }
        .sheet(isPresented: $dashboardPresented) {
            SpaceDashboardSheet(store: store, palette: palette)
                .preferredColorScheme(themeMode.preferredColorScheme)
        }
        .sheet(isPresented: $cleanupPresented) {
            SwipeCleanupDeckView(store: store, palette: palette)
                .preferredColorScheme(themeMode.preferredColorScheme)
        }
        .sheet(item: $composePrefill) { wrap in
            ComposeSheetView(store: store, palette: palette, draftText: wrap.value)
                .preferredColorScheme(themeMode.preferredColorScheme)
        }
    }

    private func navCircle(symbol: String, highlighted: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(highlighted ? palette.accent : palette.textSecondary)
                .frame(width: 36, height: 36)
                .background(palette.surfaceSubtle, in: Circle())
                .overlay(Circle().stroke(highlighted ? palette.accent.opacity(0.45) : palette.border, lineWidth: 1))
        }
    }
}

// MARK: - Full-Screen Pushed Real Content Detail Page (Enlarged Font Scale + Rename + SHA-256 Download)
struct PushedDetailPage: View {
    let item: DropItem
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    let onBack: () -> Void

    @State private var showRenameDialog = false
    @State private var draftTitle = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                        Text("返回")
                            .font(.system(size: 16.5, weight: .semibold))
                    }
                    .foregroundStyle(palette.accent)
                }
                Spacer()
                Text("\(item.type.label)详情")
                    .font(.system(size: 17.5, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button {
                    draftTitle = item.title
                    showRenameDialog = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil")
                        Text("改名")
                    }
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(palette.accent)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 50)
            .overlay(alignment: .bottom) {
                Rectangle().fill(palette.border).frame(height: 1)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title)
                            .font(.system(size: 23, weight: .heavy))
                            .foregroundStyle(palette.textPrimary)
                        HStack(spacing: 8) {
                            Text("\(item.timeDisplay) · \(item.lifeLabel)")
                                .font(.system(size: 14))
                                .foregroundStyle(palette.textSecondary)
                            if let dev = item.originDevice {
                                Text("来自 \(dev)")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(palette.accent)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2.5)
                                    .background(palette.accent.opacity(0.14), in: Capsule())
                            }
                        }
                    }

                    if item.type == .image, let uiImg = store.previewImage(for: item) {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }

                    if item.isPendingLargeDownload {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                Image(systemName: "icloud.and.arrow.down.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(palette.accent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("跨端大文件待按需拉取（\(item.formattedSize)）")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(palette.textPrimary)
                                    if let sha = item.sha256 {
                                        Text("SHA-256 指纹：\(sha.prefix(16))…")
                                            .font(.system(size: 13, design: .monospaced))
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                }
                            }
                            Button {
                                Task { await store.downloadPendingLargeFile(id: item.id) }
                            } label: {
                                HStack(spacing: 8) {
                                    if store.downloadingItemIDs.contains(item.id) {
                                        ProgressView().tint(.white)
                                        Text("正在下载并校验 SHA-256…")
                                    } else {
                                        Image(systemName: "arrow.down.circle.fill")
                                        Text("确认下载原文件（\(item.formattedSize)）")
                                    }
                                }
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            }
                        }
                        .padding(16)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.accent.opacity(0.4), lineWidth: 1))
                    }

                    Text(item.content)
                        .font(item.type == .code ? .system(size: 32, weight: .heavy, design: .monospaced) : .system(size: 17))
                        .lineSpacing(4)
                        .foregroundStyle(item.type == .code ? palette.codeFG : palette.textPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.border, lineWidth: 1))

                    if item.type == .link, let url = URL(string: item.content) {
                        Link(destination: url) {
                            Label("在浏览器中打开网页", systemImage: "safari")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                    }

                    if let localFile = store.localURL(for: item) {
                        ShareLink(item: localFile) {
                            Label("导出 / 分享原文件 (\(item.formattedSize))", systemImage: "square.and.arrow.up")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            store.copyToClipboard(item.content)
                        } label: {
                            Label("复制内容", systemImage: "doc.on.doc")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }

                        Button {
                            store.togglePin(id: item.id)
                        } label: {
                            Label(item.pinned ? "取消保存" : "永久保存", systemImage: "bookmark")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(palette.saveBlockGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                    }
                }
                .padding(18)
            }
        }
        .background(palette.background.ignoresSafeArea())
        .alert("自定义重命名", isPresented: $showRenameDialog) {
            TextField("输入新标题", text: $draftTitle)
            Button("保存") {
                store.renameItem(id: item.id, newTitle: draftTitle)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("你可以将这张图片或文件改为任意好记的名称。")
        }
    }
}

struct CardReorderDropDelegate: DropDelegate {
    let targetItem: DropItem
    @Binding var draggingID: UUID?
    let store: DropStore

    func dropEntered(info: DropInfo) {
        guard let dragged = draggingID, dragged != targetItem.id else { return }
        Task { @MainActor in
            store.moveItem(draggedID: dragged, to: targetItem.id)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingID = nil
        return true
    }
}

struct IdentifiableString: Identifiable {
    let id = UUID()
    let value: String
}
