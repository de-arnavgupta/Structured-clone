import SwiftUI
import WidgetKit

@main
struct StructWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TimelineWidget()
        SingleTaskWidget()
        InboxWidget()
        FocusLiveActivityWidget()
        NewTimelineTaskControl()
        NewInboxTaskControl()
        StartFocusControl()
    }
}
