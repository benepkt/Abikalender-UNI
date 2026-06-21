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
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.16))
                Image(systemName: iconName)
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(tint)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 5) {
                Text(context.state.moduleDisplay)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                Text(context.state.phaseDisplay)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            liveTimerText(size: 24)

            Link(destination: URL(string: "abik://focus")!) {
                Image(systemName: "arrow.up.forward.app.fill")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.15))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 12)
    }

    private var iconName: String {
        switch context.state.moduleDisplay {
        case "Pomodoro": return "timer"
        case "Stoppuhr": return "stopwatch"
        default: return "clock"
        }
    }

    private func liveTimerText(size: CGFloat) -> some View {
        Text(timerInterval: context.state.timerStartDate...context.state.timerEndDate, countsDown: context.state.countsDown)
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .monospacedDigit()
    }
}

// MARK: - ActivityConfiguration

@available(iOS 16.1, *)
struct FocusActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusLiveActivityView(context: context)
                .activityBackgroundTint(Color.clear)
                .activitySystemActionForegroundColor(Color.primary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 4) {
                        Image(systemName: focusIslandIcon(for: context.state.moduleDisplay))
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundStyle(Color(hex: context.attributes.tintHex) ?? .orange)
                        Text(context.state.moduleDisplay)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 3) {
                        Text(timerInterval: context.state.timerStartDate...context.state.timerEndDate, countsDown: context.state.countsDown)
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                        Text(context.state.phaseDisplay)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Link(destination: URL(string: "abik://focus")!) {
                        Image(systemName: context.state.isRunning ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 24, weight: .heavy))
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.state.moduleDisplay == "Pomodoro" {
                        HStack(spacing: 5) {
                            ForEach(0..<max(1, context.state.totalRounds), id: \.self) { index in
                                Capsule()
                                    .fill(index < context.state.currentRound ? (Color(hex: context.attributes.tintHex) ?? .orange) : Color.secondary.opacity(0.24))
                                    .frame(width: index == context.state.currentRound ? 18 : 8, height: 6)
                            }
                        }
                    } else {
                        Text(context.state.isRunning ? "\(context.state.moduleDisplay) läuft" : "\(context.state.moduleDisplay) pausiert")
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: focusIslandIcon(for: context.state.moduleDisplay))
            } compactTrailing: {
                Text(timerInterval: context.state.timerStartDate...context.state.timerEndDate, countsDown: context.state.countsDown)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .monospacedDigit()
            } minimal: {
                Image(systemName: focusIslandIcon(for: context.state.moduleDisplay))
            }
        }
    }

    private func focusIslandIcon(for module: String) -> String {
        switch module {
        case "Pomodoro": return "timer"
        case "Stoppuhr": return "stopwatch"
        default: return "clock"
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
