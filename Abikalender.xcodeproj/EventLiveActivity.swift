import ActivityKit
import WidgetKit
import SwiftUI

@available(iOS 16.1, *)
struct EventLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EventActivityAttributes.self) { context in
            HStack {
                Circle().fill(Color.fromHex(context.attributes.tintHex)).frame(width: 10, height: 10)
                VStack(alignment: .leading) {
                    Text(context.attributes.subjectName)
                        .font(.headline.weight(.heavy))
                    Text(context.attributes.typeDisplay + (context.state.started ? " • läuft" : " • beginnt"))
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(timerText(context))
                    .font(.title3.weight(.heavy))
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.subjectName).font(.caption2.weight(.heavy))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerText(context)).font(.headline.weight(.heavy))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.typeDisplay).font(.subheadline.weight(.heavy))
                }
            } compactLeading: {
                Text("📚")
            } compactTrailing: {
                Text(short(context))
            } minimal: {
                Text("📚")
            }
        }
    }

    private func timerText(_ ctx: ActivityViewContext<EventActivityAttributes>) -> String {
        if ctx.state.started { return "Jetzt" }
        let s = max(0, ctx.state.secondsUntilStart)
        let m = s/60
        return "T‑\(m)m"
    }
    private func short(_ ctx: ActivityViewContext<EventActivityAttributes>) -> String {
        ctx.state.started ? "Now" : "T-\(max(0, ctx.state.secondsUntilStart)/60)m"
    }
}

