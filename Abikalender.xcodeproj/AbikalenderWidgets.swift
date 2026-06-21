// AbikalenderWidgets.swift (im Widget-Target)
import WidgetKit
import SwiftUI

// Note: This file was a duplicate entry point. We keep it as a non-@main bundle
// to avoid multiple @main declarations. You can also remove this file from the
// target entirely if it’s not needed.

struct AbikalenderWidgetsBundle_Duplicate: WidgetBundle {
    var body: some Widget {
        NextLearningEventWidget()
        WeeklyLearningStatsWidget()
        if #available(iOS 16.1, *) {
            FocusActivityWidget()
            EventActivityWidget()
        }
    }
}
