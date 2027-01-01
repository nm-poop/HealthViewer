import SwiftUI

struct MetricItem: Identifiable {
    let kind: MetricKind
    let icon: String
    let color: Color
    let subtitle: String
    let value: String
    var id: String { kind.rawValue }
}

struct MetricsView: View {
    @ObservedObject var health: HealthKitManager
    @State private var search = ""

    private var items: [MetricItem] {
        [
            MetricItem(kind: .steps, icon: "figure.walk", color: Color(hex: 0x2E7CF6),
                       subtitle: "建议 8,000 步", value: "\(Fmt.grouped(health.steps)) 步"),
            MetricItem(kind: .activeEnergy, icon: "flame.fill", color: Color(hex: 0x22B573),
                       subtitle: "建议 400 千卡", value: "\(Fmt.int(health.activeEnergyKcal)) 千卡"),
            MetricItem(kind: .basalEnergy, icon: "flame.fill", color: Color(hex: 0xF59E0B),
                       subtitle: "基础能量消耗", value: "\(Fmt.int(health.basalEnergyKcal)) 千卡"),
            MetricItem(kind: .sleep, icon: "moon.zzz.fill", color: Color(hex: 0x8B5CF6),
                       subtitle: "建议 8 小时",
                       value: health.sleepHours > 0 ? Fmt.hoursMinutes(health.sleepHours) : "--"),
            MetricItem(kind: .hrv, icon: "waveform.path.ecg", color: Color(hex: 0x14B8A6),
                       subtitle: "ms", value: "\(Fmt.int(health.hrv)) ms"),
            MetricItem(kind: .heartRate, icon: "heart.fill", color: Color(hex: 0xF43F5E),
                       subtitle: "次/分", value: "\(Fmt.int(health.heartRate)) 次/分"),
            MetricItem(kind: .restingHeartRate, icon: "heart.circle.fill", color: Color(hex: 0xFB7185),
                       subtitle: "次/分", value: "\(Fmt.int(health.restingHeartRate)) 次/分"),
            MetricItem(kind: .walkingHeartRate, icon: "figure.walk.motion", color: Color(hex: 0xF97316),
                       subtitle: "次/分", value: "\(Fmt.int(health.walkingHeartRate)) 次/分"),
            MetricItem(kind: .oxygen, icon: "lungs.fill", color: Color(hex: 0x06B6D4),
                       subtitle: "%",
                       value: health.oxygenSaturation.map { "\(Int(($0 * 100).rounded())) %" } ?? "--"),
            MetricItem(kind: .respiratory, icon: "wind", color: Color(hex: 0x14B8A6),
                       subtitle: "次/分", value: "\(Fmt.oneDecimal(health.respiratoryRate)) 次/分"),
            MetricItem(kind: .distance, icon: "location.fill", color: Color(hex: 0x3B82F6),
                       subtitle: "公里", value: String(format: "%.2f 公里", health.distanceKm)),
            MetricItem(kind: .exercise, icon: "timer", color: Color(hex: 0x0EA5E9),
                       subtitle: "分钟", value: "\(Fmt.int(health.exerciseMinutes)) 分钟"),
            MetricItem(kind: .weight, icon: "scalemass.fill", color: Color(hex: 0xF59E0B),
                       subtitle: "公斤", value: "\(Fmt.oneDecimal(health.weightKg)) 公斤")
        ]
    }

    private var filtered: [MetricItem] {
        search.isEmpty ? items : items.filter { $0.kind.title.contains(search) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.subInk)
                    TextField("搜索指标", text: $search).foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .background(Theme.card, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.06)))

                ForEach(filtered) { item in
                    NavigationLink {
                        MetricDetailView(kind: item.kind, health: health)
                    } label: {
                        row(item)
                    }
                    .buttonStyle(.plain)
                }
                Color.clear.frame(height: 90)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        .navigationTitle("指标")
        .refreshable { await health.refresh() }
    }

    private func row(_ item: MetricItem) -> some View {
        HStack(spacing: 14) {
            IconBadge(icon: item.icon, color: item.color, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.kind.title).font(.headline).foregroundStyle(Theme.ink)
                Text(item.subtitle).font(.subheadline).foregroundStyle(Theme.subInk)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("最新").font(.caption).foregroundStyle(Theme.subInk)
                Text(item.value).font(.headline).foregroundStyle(Theme.ink)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold)).foregroundStyle(Theme.subInk)
        }
        .padding(16)
        .healthCard(radius: 24)
    }
}
