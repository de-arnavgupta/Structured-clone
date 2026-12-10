import AppIntents
import SwiftUI
import WidgetKit

struct NewTimelineTaskControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "StructNewTimelineTaskControl") {
            ControlWidgetButton(action: OpenNewTimelineTaskIntent()) {
                Label("New Timeline Task", systemImage: "plus.circle.fill")
            }
        }
        .displayName("Add Timeline Task")
        .description("Quickly schedule a new block on today's timeline.")
    }
}

struct NewInboxTaskControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "StructNewInboxTaskControl") {
            ControlWidgetButton(action: OpenNewInboxTaskIntent()) {
                Label("New Inbox Task", systemImage: "tray.and.arrow.down.fill")
            }
        }
        .displayName("Add Inbox Task")
        .description("Capture a task directly into your Struct Inbox.")
    }
}

struct StartFocusControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "StructStartFocusControl") {
            ControlWidgetButton(action: StartFocusQuickIntent()) {
                Label("Focus Now", systemImage: "timer")
            }
        }
        .displayName("Focus Now")
        .description("Start the Focus Timer for your active or upcoming block.")
    }
}
