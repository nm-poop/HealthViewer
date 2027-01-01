import SwiftUI

struct ContentView: View {
    @StateObject private var health = HealthKitManager()
    @State private var tab = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            Group {
                switch tab {
                case 0: HomeView(health: health)
                case 1: AnalysisView(health: health)
                default: MetricsView(health: health)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            FloatingTabBar(tab: $tab)
                .padding(.horizontal, 18)
                .padding(.bottom, 10)
        }
        .task { await health.requestAuthorization() }
    }
}

/// 底部悬浮胶囊导航（参考截图样式）
struct FloatingTabBar: View {
    @Binding var tab: Int
    private let items = [("house.fill", "首页"), ("shield.fill", "分析"), ("chart.bar.fill", "指标")]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { i in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { tab = i }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: items[i].0)
                            .font(.system(size: 21, weight: .semibold))
                        Text(items[i].1).font(.caption2)
                    }
                    .foregroundStyle(tab == i ? Theme.accent : Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(tab == i ? Theme.softCard : Color.clear,
                                in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(0.06)))
        .shadow(color: Color.black.opacity(0.10), radius: 18, x: 0, y: 8)
    }
}

#Preview {
    ContentView()
}
