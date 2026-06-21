//
//  AbikalenderWidgetsLiveActivity.swift
//  AbikalenderWidgets
//
//  Created by Benedikt on 23.12.25.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct AbikalenderWidgetsAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var emoji: String
    }

    // Fixed non-changing properties about your activity go here!
    var name: String
}

struct AbikalenderWidgetsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AbikalenderWidgetsAttributes.self) { context in
            // Lock screen/banner UI goes here
            VStack {
                Text("Hello \(context.state.emoji)")
            }
            .activityBackgroundTint(Color.cyan)
            .activitySystemActionForegroundColor(Color.black)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here.  Compose the expanded UI through
                // various regions, like leading/trailing/center/bottom
                DynamicIslandExpandedRegion(.leading) {
                    Text("Leading")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Trailing")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Bottom \(context.state.emoji)")
                    // more content
                }
            } compactLeading: {
                Text("L")
            } compactTrailing: {
                Text("T \(context.state.emoji)")
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "http://www.apple.com"))
            .keylineTint(Color.red)
        }
    }
}

extension AbikalenderWidgetsAttributes {
    fileprivate static var preview: AbikalenderWidgetsAttributes {
        AbikalenderWidgetsAttributes(name: "World")
    }
}

extension AbikalenderWidgetsAttributes.ContentState {
    fileprivate static var smiley: AbikalenderWidgetsAttributes.ContentState {
        AbikalenderWidgetsAttributes.ContentState(emoji: "😀")
     }
     
     fileprivate static var starEyes: AbikalenderWidgetsAttributes.ContentState {
         AbikalenderWidgetsAttributes.ContentState(emoji: "🤩")
     }
}

#Preview("Notification", as: .content, using: AbikalenderWidgetsAttributes.preview) {
   AbikalenderWidgetsLiveActivity()
} contentStates: {
    AbikalenderWidgetsAttributes.ContentState.smiley
    AbikalenderWidgetsAttributes.ContentState.starEyes
}
