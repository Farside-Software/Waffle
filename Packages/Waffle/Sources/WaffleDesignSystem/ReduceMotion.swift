//
//  ReduceMotion.swift
//  WaffleDesignSystem
//
//  One shared place that honours the Reduce Motion accessibility setting.
//  With it on, springs, slides and scales do not play: state changes are either
//  instant or, where `fade` is requested, a short cross-fade.
//

import SwiftUI

public enum WaffleMotion {
    /// The cross-fade used in place of a spring or a move when Reduce Motion is on.
    public static let fade: Animation = .easeInOut(duration: 0.2)

    /// The animation to use for `animation` given the Reduce Motion setting.
    /// - Returns: `animation` unchanged when motion is allowed; otherwise `nil` (instant),
    ///   or a plain fade when `fade` is true (for changes that appear or disappear).
    public static func animation(_ animation: Animation?, reduceMotion: Bool, fade: Bool = false) -> Animation? {
        guard reduceMotion else { return animation }
        return fade && animation != nil ? Self.fade : nil
    }
}

private struct ReduceMotionAnimationModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let fade: Bool
    let value: V

    func body(content: Content) -> some View {
        content.animation(WaffleMotion.animation(animation, reduceMotion: reduceMotion, fade: fade), value: value)
    }
}

private struct ReduceMotionTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let transition: AnyTransition

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : transition)
    }
}

public extension View {
    /// `animation(_:value:)` that is replaced by nothing (or a fade) when Reduce Motion is on.
    func waffleAnimation<V: Equatable>(_ animation: Animation?, fade: Bool = false, value: V) -> some View {
        modifier(ReduceMotionAnimationModifier(animation: animation, fade: fade, value: value))
    }

    /// `transition(_:)` that becomes a plain fade when Reduce Motion is on.
    func waffleTransition(_ transition: AnyTransition) -> some View {
        modifier(ReduceMotionTransitionModifier(transition: transition))
    }
}
