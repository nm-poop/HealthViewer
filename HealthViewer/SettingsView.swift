import SwiftUI
import UserNotifications

struct SettingsView: View {
    @ObservedObject var health: HealthKitManager
    @AppStorage("appearance") private var appearance = 0   // 0 跟随系统 1 浅色 2 深色
    @AppStorage("stepGoal") private var stepGoal = 8000
    @AppStorage("sleepGoal") private var sleepGoal = 8.0
    @AppStorage("bedtimeReminder") private var bedtimeReminder = false
    @AppStorage("bedtimeHour") private var bedtimeHour = 23
    @AppStorage("walkReminder") private var walkReminder = false
    @State private var showReport = false

    var body: some View {
        List {
            Section("外观") {
                Picker("深色 / 浅色", selection: $appearance) {
                    Text("跟随系统").tag(0)
                    Text("浅色").tag(1)
                    Text("深色").tag(2)
                }
            }

            Section("健康数据权限") {
                HStack {
                    Text("状态")
                    Spacer()
                    Text(health.authStatusText)
                        .font(.subheadline)
                        .foregroundStyle(health.hasAnyData ? .green : .orange)
                        .multilineTextAlignment(.trailing)
                }
                Button("重新请求授权并刷新") {
                    Task { await health.requestAuthorization() }
                }
                Button("打开系统设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Text("如果读不到数据：打开「健康」App → 点右上角头像 → App 与服务 → HealthViewer，确认所有类别都打开。如果列表里没有本 App，说明签名时健康权限被去掉了，需要换一种签名方式重新安装。")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Section("数据诊断") {
                diagRow("上次刷新", health.lastRefresh?.formatted(date: .omitted, time: .standard) ?? "未刷新")
                diagRow("今日步数", "\(Fmt.grouped(health.steps)) 步")
                diagRow("昨晚睡眠", health.sleepHours > 0 ? Fmt.hoursMinutes(health.sleepHours) : "无记录")
                diagRow("最新 HRV", health.hrv.map { "\(Fmt.int($0)) ms" } ?? "无记录")
                diagRow("最新心率", health.heartRate.map { "\(Fmt.int($0)) 次/分" } ?? "无记录")
                diagRow("体重", health.weightKg.map { "\(Fmt.oneDecimal($0)) 公斤" } ?? "无记录")
                if let error = health.errorMessage {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
            }

            Section("目标") {
                Stepper("每日步数目标：\(Fmt.grouped(Double(stepGoal))) 步",
                        value: $stepGoal, in: 2000...20000, step: 500)
                Stepper("睡眠目标：\(String(format: "%.1f", sleepGoal)) 小时",
                        value: $sleepGoal, in: 6...10, step: 0.5)
            }

            Section("提醒") {
                Toggle("睡前提醒", isOn: $bedtimeReminder)
                    .onChange(of: bedtimeReminder) { _, on in updateReminders(enabled: on) }
                if bedtimeReminder {
                    Stepper("提醒时间：\(bedtimeHour):00", value: $bedtimeHour, in: 20...23)
                        .onChange(of: bedtimeHour) { _, _ in updateReminders(enabled: true) }
                }
                Toggle("下午走动提醒（15:00）", isOn: $walkReminder)
                    .onChange(of: walkReminder) { _, on in updateReminders(enabled: on) }
            }

            Section("报告") {
                Button("查看并分享健康报告") { showReport = true }
                ShareLink(item: health.reportText) {
                    Label("分享健康报告", systemImage: "square.and.arrow.up")
                }
            }

            Section("关于") {
                diagRow("版本", "1.1")
                diagRow("数据来源", "Apple 健康（本机读取）")
                Text("健康分与压力分是参考换算，不是医疗诊断。数据只在本机处理，不上传服务器。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设置")
        .sheet(isPresented: $showReport) {
            NavigationStack {
                ScrollView {
                    Text(health.reportText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .navigationTitle("健康报告")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { showReport = false }
                    }
                }
            }
        }
    }

    private func diagRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }

    private func updateReminders(enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["bedtime", "walk"])
        guard bedtimeReminder || walkReminder else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            if bedtimeReminder {
                let content = UNMutableNotificationContent()
                content.title = "该准备睡觉了"
                content.body = "放下手机，早点休息，明天状态会更好。"
                var date = DateComponents(); date.hour = bedtimeHour; date.minute = 0
                let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
                center.add(UNNotificationRequest(identifier: "bedtime", content: content, trigger: trigger))
            }
            if walkReminder {
                let content = UNMutableNotificationContent()
                content.title = "起来走一走"
                content.body = "久坐一下午了，活动几分钟，步数也涨一涨。"
                var date = DateComponents(); date.hour = 15; date.minute = 0
                let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
                center.add(UNNotificationRequest(identifier: "walk", content: content, trigger: trigger))
            }
        }
    }
}
