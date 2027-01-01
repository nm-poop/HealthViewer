import SwiftUI
import Charts

struct HomeView: View {
    @ObservedObject var health: HealthKitManager
    @State private var showRealtime = false   // false = HRV，true = 实时心率

    private var ringValue: Double? { showRealtime ? health.heartRate : health.hrv }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                header
                ringSection
                statusSection
                twoSmallCards
                hrvChartCard
                moreIndicators
                if let error = health.errorMessage {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
                Color.clear.frame(height: 84)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        .refreshable { await health.refresh() }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack {
            Text("健康")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.ink)
            Spacer()
            HStack(spacing: 0) {
                segmentButton("HRV", selected: !showRealtime) { showRealtime = false }
                segmentButton("实时", selected: showRealtime) { showRealtime = true }
            }
            .padding(4)
            .background(Theme.card, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.06)))
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
        }
    }

    private func segmentButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(selected ? Theme.softCard : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 圆环 + 吉祥物

    private var ringSection: some View {
        ZStack {
            // 刻度
            ForEach(0..<60, id: \.self) { i in
                Capsule()
                    .fill(Theme.subInk.opacity(0.35))
                    .frame(width: 2, height: i % 5 == 0 ? 9 : 5)
                    .offset(y: -118)
                    .rotationEffect(.degrees(Double(i) * 6))
            }
            // 彩虹圆环
            Circle()
                .stroke(Theme.ringGradient, style: StrokeStyle(lineWidth: 17, lineCap: .round))
                .frame(width: 272, height: 272)
            BearMascot()
                .offset(y: -14)
            VStack {
                Spacer()
                Text(Fmt.int(ringValue))
                    .font(.system(size: 62, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            .frame(height: 330)
        }
        .frame(height: 340)
    }

    private var statusSection: some View {
        VStack(spacing: 6) {
            Text(showRealtime ? "心率实时" : health.statusText)
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Theme.statusGradient)
            Text(showRealtime
                 ? "最新心率 · \(Fmt.int(health.heartRate)) 次/分 · \(Fmt.relative(health.heartRateDate))"
                 : "最新 HRV · \(Fmt.int(health.hrv)) ms · \(Fmt.relative(health.hrvDate))")
                .font(.subheadline)
                .foregroundStyle(Theme.subInk)
        }
    }

    private var twoSmallCards: some View {
        HStack(spacing: 14) {
            smallCard(title: "今日整体压力",
                      value: health.stressScore.map { "\($0) 分" } ?? "--",
                      color: Theme.accent)
            smallCard(title: "昨晚睡眠",
                      value: health.sleepHours > 0 ? Fmt.hoursMinutes(health.sleepHours) : "--",
                      color: Color(hex: 0x8B5CF6))
        }
    }

    private func smallCard(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 2) {
                Text(title).font(.subheadline).foregroundStyle(Theme.subInk)
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(Theme.subInk)
            }
            Text(value).font(.title3.weight(.semibold)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.softCard.opacity(0.65), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: - HRV 趋势图

    private var hrvChartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if health.hrvHistory.count > 1 {
                Chart {
                    RectangleMark(yStart: .value("下限", 23), yEnd: .value("上限", 39))
                        .foregroundStyle(Theme.accent.opacity(0.10))
                    ForEach(health.hrvHistory) { point in
                        LineMark(x: .value("时间", point.date), y: .value("HRV", point.value))
                            .foregroundStyle(Theme.accent)
                            .interpolationMethod(.catmullRom)
                        PointMark(x: .value("时间", point.date), y: .value("HRV", point.value))
                            .foregroundStyle(point.value >= 50 ? Color.green
                                             : point.value >= 30 ? Theme.accent : Color.orange)
                            .symbolSize(46)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.05))
                        AxisValueLabel(format: .dateTime.hour())
                    }
                }
                .chartYAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.05))
                        AxisValueLabel()
                    }
                }
                .frame(height: 190)
            } else {
                Text("暂无近 24 小时 HRV 记录")
                    .font(.subheadline).foregroundStyle(Theme.subInk)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
            HStack(spacing: 16) {
                legendDot(.orange, "注意压力")
                legendDot(Theme.accent, "状态正常")
                legendDot(.green, "元气满满")
            }
            .font(.caption)
            .foregroundStyle(Theme.subInk)
            Text("参考 HRV 正常范围：23-39 ms")
                .font(.caption).foregroundStyle(Theme.subInk)
        }
        .padding(18)
        .healthCard()
    }

    private func legendDot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().stroke(color, lineWidth: 2).frame(width: 9, height: 9)
            Text(text)
        }
    }

    // MARK: - 更多健康指标

    private var moreIndicators: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("更多健康指标")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.ink)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                IndicatorTile(icon: "bed.double.fill", color: Color(hex: 0x8B5CF6),
                              headline: health.sleepHours >= 7 ? "睡得不错" : "睡眠偏短",
                              detail: health.sleepHours > 0 ? Fmt.hoursMinutes(health.sleepHours) : "--",
                              progress: min(health.sleepHours / 8, 1), caption: "睡眠时长")
                IndicatorTile(icon: "figure.walk", color: Color(hex: 0x2E7CF6),
                              headline: "\(Fmt.grouped(health.steps)) 步",
                              detail: String(format: "%.2f 公里", health.distanceKm),
                              progress: min(health.steps / 8000, 1), caption: "今日步数")
                IndicatorTile(icon: "flame.fill", color: Color(hex: 0x22B573),
                              headline: "\(Fmt.int(health.activeEnergyKcal)) 千卡",
                              detail: "运动 \(Fmt.int(health.exerciseMinutes)) 分钟",
                              progress: min(health.activeEnergyKcal / 400, 1), caption: "活动能量")
                IndicatorTile(icon: "scalemass.fill", color: Color(hex: 0xF59E0B),
                              headline: "\(Fmt.oneDecimal(health.weightKg)) 公斤",
                              detail: "最新体重",
                              progress: 0.6, caption: "体重")
                IndicatorTile(icon: "lungs.fill", color: Color(hex: 0x06B6D4),
                              headline: health.oxygenSaturation.map { "\(Int(($0 * 100).rounded())) %" } ?? "--",
                              detail: "血氧饱和度",
                              progress: health.oxygenSaturation ?? 0, caption: "血氧")
                IndicatorTile(icon: "wind", color: Color(hex: 0x14B8A6),
                              headline: "\(Fmt.oneDecimal(health.respiratoryRate)) 次/分",
                              detail: "呼吸频率",
                              progress: min((health.respiratoryRate ?? 0) / 24, 1), caption: "呼吸")
            }
        }
    }
}

struct IndicatorTile: View {
    let icon: String
    let color: Color
    let headline: String
    let detail: String
    let progress: Double
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(color.gradient)
                .frame(height: 52)
            Text(headline)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(detail)
                .font(.subheadline).foregroundStyle(Theme.subInk)
                .lineLimit(1).minimumScaleFactor(0.8)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track).frame(height: 7)
                    Capsule().fill(color.gradient)
                        .frame(width: max(10, geo.size.width * min(max(progress, 0), 1)), height: 7)
                }
            }
            .frame(height: 7)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .healthCard(radius: 28)
        .overlay(alignment: .bottom) {
            Text(caption)
                .font(.subheadline).foregroundStyle(Theme.subInk)
                .offset(y: 24)
        }
        .padding(.bottom, 26)
    }
}

/// 纯 SwiftUI 绘制的可爱小熊吉祥物
struct BearMascot: View {
    var body: some View {
        ZStack {
            // 耳朵
            Circle().fill(Color(hex: 0xE8B98A)).frame(width: 56, height: 56).offset(x: -62, y: -58)
            Circle().fill(Color(hex: 0xE8B98A)).frame(width: 56, height: 56).offset(x: 62, y: -58)
            Circle().fill(Color(hex: 0xF6D7B8)).frame(width: 28, height: 28).offset(x: -62, y: -58)
            Circle().fill(Color(hex: 0xF6D7B8)).frame(width: 28, height: 28).offset(x: 62, y: -58)
            // 脸
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xF2C894), Color(hex: 0xE8B98A)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 168, height: 148)
            // 腮红
            Ellipse().fill(Color(hex: 0xFF9E9E).opacity(0.75)).frame(width: 26, height: 15).offset(x: -52, y: 16)
            Ellipse().fill(Color(hex: 0xFF9E9E).opacity(0.75)).frame(width: 26, height: 15).offset(x: 52, y: 16)
            // 眼睛
            eye.offset(x: -34, y: -8)
            eye.offset(x: 34, y: -8)
            // 口鼻
            Ellipse().fill(Color(hex: 0xFFF3E2)).frame(width: 62, height: 46).offset(y: 30)
            Ellipse().fill(Color(hex: 0x5B3A29)).frame(width: 20, height: 14).offset(y: 20)
            Path { p in
                p.move(to: CGPoint(x: 0, y: 0))
                p.addQuadCurve(to: CGPoint(x: 16, y: 2), control: CGPoint(x: 8, y: 12))
                p.move(to: CGPoint(x: 0, y: 0))
                p.addQuadCurve(to: CGPoint(x: -16, y: 2), control: CGPoint(x: -8, y: 12))
            }
            .stroke(Color(hex: 0x5B3A29), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 32, height: 14)
            .offset(y: 34)
            // 头顶小花
            Image(systemName: "camera.macro")
                .font(.system(size: 30))
                .foregroundStyle(Color(hex: 0xE879C6))
                .offset(x: 66, y: -34)
        }
        .frame(width: 190, height: 180)
    }

    private var eye: some View {
        ZStack {
            Circle().fill(Color(hex: 0x2B2118)).frame(width: 17, height: 21)
            Circle().fill(.white).frame(width: 6, height: 6).offset(x: 3, y: -5)
        }
    }
}
