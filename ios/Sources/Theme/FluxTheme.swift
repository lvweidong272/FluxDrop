import SwiftUI
import UIKit

enum FluxThemeMode: String, CaseIterable {
    case darkCosmos = "dark"
    case appleLight = "light"

    var displayName: String {
        switch self {
        case .darkCosmos: return "暗夜流光"
        case .appleLight: return "极简浅色"
        }
    }

    var preferredColorScheme: ColorScheme {
        switch self {
        case .darkCosmos: return .dark
        case .appleLight: return .light
        }
    }
}

struct FluxPalette {
    let mode: FluxThemeMode
    var isDark: Bool { mode == .darkCosmos }

    var background: Color {
        isDark ? Color(hex: 0x0B0D18) : Color(hex: 0xF5F7FC)
    }

    var surface: Color {
        isDark ? Color(hex: 0x15192B) : Color.white
    }

    var surfaceSubtle: Color {
        isDark ? Color(hex: 0x1D223A) : Color(hex: 0xEEF2F9)
    }

    var border: Color {
        isDark ? Color(hex: 0x94A3FF, alpha: 0.12) : Color(hex: 0x0F172A, alpha: 0.06)
    }

    var accent: Color {
        isDark ? Color(hex: 0x7C3AED) : Color(hex: 0x2563EB)
    }

    var accentGradient: LinearGradient {
        isDark
            ? LinearGradient(colors: [Color(hex: 0x8B5CF6), Color(hex: 0x6366F1)], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [Color(hex: 0x3B82F6), Color(hex: 0x2563EB)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var ringGradient: AngularGradient {
        AngularGradient(
            colors: [Color(hex: 0xA855F7), Color(hex: 0x6366F1), Color(hex: 0x22D3EE), Color(hex: 0xA855F7)],
            center: .center
        )
    }

    var saveBlockGradient: LinearGradient {
        LinearGradient(
            colors: isDark ? [Color(hex: 0x8B5CF6), Color(hex: 0x6366F1)] : [Color(hex: 0x4F46E5), Color(hex: 0x2563EB)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var deleteBlockGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0xF43F5E), Color(hex: 0xE11D48)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var textPrimary: Color {
        isDark ? Color(hex: 0xF8FAFC) : Color(hex: 0x0F172A)
    }

    var textSecondary: Color {
        isDark ? Color(hex: 0x94A3B8) : Color(hex: 0x64748B)
    }

    var textTertiary: Color {
        isDark ? Color(hex: 0x64748B) : Color(hex: 0x94A3B8)
    }

    // Duotone Squircle Tile Gradients
    var docTileBG: LinearGradient {
        LinearGradient(
            colors: isDark ? [Color(hex: 0x162447), Color(hex: 0x111A36)] : [Color(hex: 0xE8F1FF), Color(hex: 0xDBEAFE)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
    var docFG: Color { Color(hex: 0x3B82F6) }

    var linkTileBG: LinearGradient {
        LinearGradient(
            colors: isDark ? [Color(hex: 0x112A3E), Color(hex: 0x0E1E30)] : [Color(hex: 0xE0F7FF), Color(hex: 0xCFFAFE)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
    var linkFG: Color { Color(hex: 0x0EA5E9) }

    var codeTileBG: LinearGradient {
        LinearGradient(
            colors: isDark ? [Color(hex: 0x0F2D2A), Color(hex: 0x0C2122)] : [Color(hex: 0xE3FBF0), Color(hex: 0xD1FAE5)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
    var codeFG: Color { Color(hex: 0x10B981) }

    var fileTileBG: LinearGradient {
        LinearGradient(
            colors: isDark ? [Color(hex: 0x241B4B), Color(hex: 0x191336)] : [Color(hex: 0xF1EBFF), Color(hex: 0xEDE9FE)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
    var fileFG: Color { Color(hex: 0x8B5CF6) }

    var saveTileBG: LinearGradient {
        LinearGradient(
            colors: isDark ? [Color(hex: 0x312319), Color(hex: 0x221814)] : [Color(hex: 0xFFF6E0), Color(hex: 0xFEF3C7)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
    var saveFG: Color { Color(hex: 0xF59E0B) }
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

enum Haptics {
    static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func rigid() { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}
