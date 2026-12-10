import SwiftUI
import TipKit

struct DragPlusFABTip: Tip {
    var title: Text {
        Text("Drag + directly onto your timeline")
    }

    var message: Text? {
        Text("Hold and drag + onto any time slot, All-Day, or Inbox.")
    }

    var image: Image? {
        Image(systemName: "hand.draw.fill")
    }
}

struct TapSecondsHideTip: Tip {
    var title: Text {
        Text("Tap the timer to hide seconds")
    }

    var message: Text? {
        Text("If ticking seconds feel stressful, tap the countdown digits anytime for a calmer view.")
    }

    var image: Image? {
        Image(systemName: "timer")
    }
}
