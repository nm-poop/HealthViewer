import SwiftUI
import UIKit

extension Color {
    init(hex: UInt) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    /// 跟随系统深色 / 浅色自动切换
    static func adaptive(light: UInt, dark: UInt) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: Double((dark >> 16) & 0xFF) / 255,
                          green: Double((dark >> 8) & 0xFF) / 255,
                          blue: Double(dark & 0xFF) / 255, alpha: 1)
                : UIColor(red: Double((light >> 16) & 0xFF) / 255,
                          green: Double((light >> 8) & 0xFF) / 255,
                          blue: Double(light & 0xFF) / 255, alpha: 1)
        })
    }
}

enum Theme {
    static let ink = Color.adaptive(light: 0x16265C, dark: 0xF2F5FF)          // 深藏青标题
    static let subInk = Color.adaptive(light: 0x7C86A8, dark: 0x9AA6C7)       // 灰蓝副标题
    static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x1B2238)         // 卡片
    static let softCard = Color.adaptive(light: 0xE9EAF2, dark: 0x232B45)     // 浅灰小卡
    static let track = Color.adaptive(light: 0xE3E6F0, dark: 0x2A3350)
    static let bgTop = Color.adaptive(light: 0xEFF1F9, dark: 0x0B1020)
    static let bgBottom = Color.adaptive(light: 0xF6F3FA, dark: 0x141A2E)
    static let accent = Color(hex: 0x2E7CF6)

    static var background: LinearGradient {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)
    }

    static let ringGradient = AngularGradient(
        colors: [Color(hex: 0xFF5A4E), Color(hex: 0xC86DD7), Color(hex: 0x5B8DEF),
                 Color(hex: 0x7FC8BC), Color(hex: 0xF5C542), Color(hex: 0xFF5A4E)],
        center: .center,
        startAngle: .degrees(130),
        endAngle: .degrees(490)
    )

    static let statusGradient = LinearGradient(
        colors: [Color(hex: 0xF5A623), Color(hex: 0xF2709C), Color(hex: 0xC86DD7)],
        startPoint: .leading, endPoint: .trailing
    )
}

struct CardModifier: ViewModifier {
    var radius: CGFloat = 26
    func body(content: Content) -> some View {
        content
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: Color.black.opacity(0.05), radius: 14, x: 0, y: 6)
    }
}

extension View {
    func healthCard(radius: CGFloat = 26) -> some View {
        modifier(CardModifier(radius: radius))
    }
}

/// 彩色圆形图标（指标列表 / 维度卡通用）
struct IconBadge: View {
    let icon: String
    let color: Color
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.16))
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
    }
}
