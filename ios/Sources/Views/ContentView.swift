import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var store = DropStore()
    @AppStorage("fluxdrop_theme_v4") private var storedTheme: String = FluxThemeMode.darkCosmos.rawValue
    @AppStorage("fluxdrop_onboarded_v1") private var hasSeenOnboarding: Bool = false

    @State private var dashboardPresented = false
    @State private var cleanupPresented = false
    @State private var onboardingPresented = false
    @State private var composePrefill: IdentifiableString?
    @State private var pushedItem: DropItem?
    @State private var edgePopOffset: CGFloat = 0
    @State private var searchCollapsed = false
    @State private var draggingItemID: UUID?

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
                        // Header ("闪存舱 · FluxDrop")
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline, spacing: 7) {
                                    Text("闪存舱")
                                        .font(.system(size: 23, weight: .heavy))
                                        .foregroundStyle(palette.textPrimary)
                                    Text("FluxDrop")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(palette.accent)
                                }
                                Text("随手存 · 自动过期 · 简单高效")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.textSecondary)
                            }

                            Spacer()

                            HStack(spacing: 8) {
                                if searchCollapsed {
                                    navCircle(symbol: "magnifyingglass") {
                                        Haptics.light()
                                        withAnimation(.easeOut(duration: 0.24)) {
                                            searchCollapsed = false
                                        }
                                    }
                                    .transition(.scale.combined(with: .opacity))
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
                        .padding(.horizontal, 18)
                        .padding(.top, 12)
                        .padding(.bottom, 10)

                        // Unified Scroll Stream: Search Bar scrolls naturally, Filter Row pins cleanly at top!
                        ScrollViewReader { scrollProxy in
                            ScrollView {
                                LazyVStack(spacing: 10, pinnedViews: [.sectionHeaders]) {
                                    // Natural Scrollable Search Bar (Zero height jump / Zero clipping!)
                                    HStack(spacing: 8) {
                                        Image(systemName: "magnifyingglass")
                                            .font(.system(size: 14))
                                            .foregroundStyle(palette.textTertiary)
                                        TextField("搜索内容...", text: $store.searchText)
                                            .font(.system(size: 14))
                                            .foregroundStyle(palette.textPrimary)
                                    }
                                    .padding(.horizontal, 13)
                                    .frame(height: 40)
                                    .background(palette.surfaceSubtle, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(palette.border, lineWidth: 1))
                                    .padding(.horizontal, 16)
                                    .id("topSearchAnchor")

                                    Section {
                                        ForEach(store.filteredItems) { item in
                                            DropCardView(
                                                item: item,
                                                palette: palette,
                                                localImageURL: store.localURL(for: item),
                                                onTap: {
                                                    edgePopOffset = W
                                                    pushedItem = item
                                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.90)) {
                                                        edgePopOffset = 0
                                                    }
                                                },
                                                onToggleTop: { store.toggleTop(id: item.id) },
                                                onTogglePin: { store.togglePin(id: item.id) },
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
                                            HStack(spacing: 7) {
                                                ForEach(DropFilter.allCases) { filter in
                                                    let active = store.activeFilter == filter
                                                    Button {
                                                        Haptics.light()
                                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                                            store.activeFilter = filter
                                                        }
                                                    } label: {
                                                        Text(filter.rawValue)
                                                            .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                                                            .foregroundStyle(active ? .white : palette.textSecondary)
                                                            .padding(.horizontal, 13)
                                                            .padding(.vertical, 6)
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
                                            .padding(.vertical, 6)
                                        }
                                        .background(palette.background)
                                    }
                                    // Subtle KevinStudio Signature & Multi-Platform Roadmap Colophon
                                    VStack(spacing: 4) {
                                        Capsule()
                                            .fill(palette.border)
                                            .frame(width: 34, height: 1.5)
                                            .padding(.bottom, 6)
                                        Text("闪存舱 FluxDrop · by KevinStudio")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(palette.textSecondary.opacity(0.85))
                                        Text("等待上架 iOS · 后续会适配 Android、HarmonyOS")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(palette.textTertiary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 14)
                                }
                                .padding(.bottom, 118)
                            }
                            .onChange(of: searchCollapsed) { _, isCol in
                                if !isCol {
                                    withAnimation(.easeOut(duration: 0.25)) {
                                        scrollProxy.scrollTo("topSearchAnchor", anchor: .top)
                                    }
                                }
                            }
                        }
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 12)
                                .onChanged { val in
                                    if val.translation.height < -32 && !searchCollapsed {
                                        withAnimation(.easeOut(duration: 0.2)) { searchCollapsed = true }
                                    } else if val.translation.height > 32 && searchCollapsed {
                                        withAnimation(.easeOut(duration: 0.2)) { searchCollapsed = false }
                                    }
                                }
                        )
                        .scrollDismissesKeyboard(.interactively)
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
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color(hex: 0xF87171))
                            Text("已删除「\(pending.item.title)」")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                store.undoLastDelete()
                            } label: {
                                Text("撤销")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 6)
                                    .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                        .padding(.leading, 14)
                        .padding(.trailing, 8)
                        .frame(height: 46)
                        .background(Color(hex: 0x1C2237), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 84)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // Floating "+" Squircle FAB with Rich Outer Drop-Shadow
                    Button {
                        Haptics.medium()
                        composePrefill = IdentifiableString(value: "")
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: palette.accent.opacity(0.48), radius: 14, y: 7)
                            .shadow(color: .black.opacity(palette.isDark ? 0.42 : 0.16), radius: 5, y: 3)
                    }
                    .padding(.trailing, 18)
                    .padding(.bottom, store.undoState != nil ? 136 : 80)
                    .animation(.easeOut(duration: 0.25), value: store.undoState != nil)
                }
                // Exact 1/3 Parallax Speed Offset!
                .offset(x: pushedItem != nil ? -CGFloat(1.0 - popProgress) * (W / 3.0) : 0)

                // LAYER 2: FLOATING TOAST PILL (Dynamic Feedback)
                if let toast = store.activeToast {
                    VStack {
                        HStack(spacing: 7) {
                            Image(systemName: toast.sfSymbol)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                            Text(toast.text)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color(hex: 0x090C16).opacity(0.92), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
                        .shadow(color: .black.opacity(0.28), radius: 12, y: 5)
                        .padding(.top, 6)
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
                                // Complete return vs snap back by distance & velocity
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
        .fullScreenCover(isPresented: $onboardingPresented) {
            OnboardingView(palette: palette) {
                hasSeenOnboarding = true
                onboardingPresented = false
            }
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

    private func navCircle(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 34, height: 34)
                .background(palette.surfaceSubtle, in: Circle())
                .overlay(Circle().stroke(palette.border, lineWidth: 1))
        }
    }
}

// MARK: - Full-Screen Pushed Real Content Detail Page
struct PushedDetailPage: View {
    let item: DropItem
    @ObservedObject var store: DropStore
    let palette: FluxPalette
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                        Text("返回")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(palette.accent)
                }
                Spacer()
                Text("\(item.type.label)详情")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text("左缘右滑返回")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textTertiary)
            }
            .padding(.horizontal, 16)
            .frame(height: 46)
            .overlay(alignment: .bottom) {
                Rectangle().fill(palette.border).frame(height: 1)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundStyle(palette.textPrimary)
                        Text("\(item.timeDisplay) · \(item.lifeLabel)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.textSecondary)
                    }

                    if item.type == .image, let url = store.localURL(for: item), let uiImg = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    Text(item.content)
                        .font(item.type == .code ? .system(size: 28, weight: .heavy, design: .monospaced) : .system(size: 15))
                        .foregroundStyle(item.type == .code ? palette.codeFG : palette.textPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(15)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.border, lineWidth: 1))

                    if item.type == .link, let url = URL(string: item.content) {
                        Link(destination: url) {
                            Label("在浏览器中打开真实网页", systemImage: "safari")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    if let localFile = store.localURL(for: item) {
                        ShareLink(item: localFile) {
                            Label("打开 / 导出真实原文件 (\(item.formattedSize))", systemImage: "square.and.arrow.up")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(palette.accentGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            store.copyToClipboard(item.content)
                        } label: {
                            Label("复制内容", systemImage: "doc.on.doc")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        Button {
                            store.togglePin(id: item.id)
                        } label: {
                            Label(item.pinned ? "取消保存" : "永久保存", systemImage: "bookmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(palette.saveBlockGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding(18)
            }
        }
        .background(palette.background.ignoresSafeArea())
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
