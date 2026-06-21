import ActivityKit
import WidgetKit
import SwiftUI

@available(iOS 16.1, *)
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            // Lock Screen / Banner
            HStack {
                Circle().fill(Color.fromHex(context.attributes.tintHex)).frame(width: 10, height: 10)
                VStack(alignment: .leading) {
                    Text(context.attributes.subjectName ?? "Fokus")
                        .font(.headline.weight(.heavy))
                    Text(context.attributes.typeDisplay)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(timeString(context.state.remainingSeconds))
                    .font(.title3.weight(.heavy))
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.typeDisplay).font(.caption2.weight(.heavy))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timeString(context.state.remainingSeconds)).font(.headline.weight(.heavy))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.subjectName ?? "Fokus").font(.subheadline.weight(.heavy))
                }
            } compactLeading: {
                Text("⏱")
            } compactTrailing: {
                Text(shortTime(context.state.remainingSeconds))
            } minimal: {
                Text("⏱")
            }
        }
    }

    private func timeString(_ s: Int) -> String {
        let m = max(0, s)/60, r = max(0, s)%60
        return String(format: "%02d:%02d", m, r)
    }
    private func shortTime(_ s: Int) -> String {
        let m = max(0, s)/60
        return "\(m)m"
    }
}

