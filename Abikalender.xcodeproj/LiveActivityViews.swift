// LiveActivityViews.swift
import ActivityKit
import WidgetKit
import SwiftUI

// MARK: - Fokus Activity UI

@available(iOS 16.1, *)
struct FocusLiveActivityView: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    private var tint: Color {
        Color(hex: context.attributes.tintHex) ?? .orange
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(context.attributes.typeDisplay)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)
                Text(timeString(context.state.remainingSeconds))
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
            }
            Spacer()
            Link(destination: URL(string: "abik://focus")!) {
                Text(context.state.isRunning ? "Öffnen" : "Weiter")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(tint.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 12)
    }

    private func timeString(_ sec: Int) -> String {
        let m = max(0, sec) / 60
        let s = max(0, sec) % 60
        return String(format: "%02d:%02d", m, s)
    }
}

// MARK: - Event Activity UI

@available(iOS 16.1, *)
struct EventLiveActivityView: View {
    let context: ActivityViewContext<EventActivityAttributes>

    private var tint: Color {
        Color(hex: context.attributes.tintHex) ?? .orange
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(context.attributes.subjectName) • \(context.attributes.typeDisplay)")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(countdownText())
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
            }
            Spacer()
            Link(destination: URL(string: "abik://event?id=\(context.id)")!) {
                Text("Öffnen")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(tint.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 12)
    }

    private func countdownText() -> String {
        if context.state.started { return "Startet jetzt" }
        let s = max(0, context.state.secondsUntilStart)
        let m = s / 60
        let sec = s % 60
        if m == 0 { return "Beginnt in \(sec)s" }
        return "Beginnt in \(m) min"
    }
}

// MARK: - ActivityConfiguration

@available(iOS 16.1, *)
struct FocusActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusLiveActivityView(context: context)
                .activityBackgroundTint(.clear)
                .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Fokus")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(timeString(context.state.remainingSeconds))
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Link(destination: URL(string: "abik://focus")!) {
                        Image(systemName: "playpause.fill")
                    }
                }
            } compactLeading: {
                Image(systemName: "timer")
            } compactTrailing: {
                Text(shortTime(context.state.remainingSeconds))
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }

    private func timeString(_ sec: Int) -> String {
        let m = max(0, sec) / 60
        let s = max(0, sec) % 60
        return String(format: "%02d:%02d", m, s)
    }
    private func shortTime(_ sec: Int) -> String {
        let m = max(0, sec) / 60
        return "\(m)m"
    }
}

@available(iOS 16.1, *)
struct EventActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EventActivityAttributes.self) { context in
            EventLiveActivityView(context: context)
                .activityBackgroundTint(.clear)
                .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text("Beginnt bald")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Link(destination: URL(string: "abik://event?id=\(context.id)")!) {
                        Label("Öffnen", systemImage: "arrow.right.circle.fill")
                    }
                }
            } compactLeading: {
                Image(systemName: "calendar")
            } compactTrailing: {
                Text("in \(max(0, context.state.secondsUntilStart/60))m")
            } minimal: {
                Image(systemName: "calendar")
            }
        }
    }
}

// MARK: - kleine Color-Init aus Hex

extension Color {
    init?(hex: String) {
        var s = hex
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        let r = Double((v >> 16) & 0xFF) / 255.0
        let g = Double((v >> 8) & 0xFF) / 255.0
        let b = Double(v & 0xFF) / 255.0
        self = Color(red: r, green: g, blue: b)
    }
}
