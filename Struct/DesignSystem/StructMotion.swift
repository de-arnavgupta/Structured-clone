import SwiftUI

enum StructMotion {
    static let snappy = Animation.snappy(duration: 0.28, extraBounce: 0.08)
    static let bouncy = Animation.bouncy(duration: 0.42, extraBounce: 0.22)
    static let gentle = Animation.smooth(duration: 0.34)
    static let crispTap = Animation.snappy(duration: 0.22, extraBounce: 0.05)

    static func run(_ animation: Animation, reduceMotion: Bool, _ updates: () -> Void) {
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.16), updates)
        } else {
            withAnimation(animation, updates)
        }
    }
}
