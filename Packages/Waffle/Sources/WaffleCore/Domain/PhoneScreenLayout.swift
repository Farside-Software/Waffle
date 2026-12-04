//
//  PhoneScreenLayout.swift
//  WaffleCore
//
//  Where the pane workspace, the control bar and (in desk mode) the control deck sit on
//  an iPhone or iPhone Duo screen. Pure geometry so the "nothing crosses the fold" and
//  "controls don't crowd the web content" rules are host-tested.
//

import CoreGraphics
import Foundation

nonisolated public struct PhoneScreenLayout: Equatable, Sendable {
    /// Where the panes live.
    public var workspace: CGRect
    /// The compact control bar; nil in desk mode (the deck replaces it).
    public var bar: CGRect?
    /// Desk mode: the flat half holding the pane switcher, timers and layouts.
    public var deck: CGRect?
    /// The fold in the workspace's own coordinates, when panes must respect it.
    public var fold: FoldGutter?
    /// Groups A and B sit side by side (true) or stacked (false).
    public var primaryIsHorizontal: Bool

    public static let barHeight: CGFloat = 56
    public static let margin: CGFloat = 6
    public static let maxBarWidth: CGFloat = 520
    /// The trailing control column's least width (the Duo's system strip is about this wide).
    public static let toolbarStripWidth: CGFloat = 76

    /// - Parameters:
    ///   - size: the full screen, including safe areas.
    ///   - safe: safe-area insets (top, leading, bottom, trailing).
    ///   - fold: the fold in screen coordinates, or nil when the SDK reports none.
    ///   - mode: compact or the Duo's inner display.
    ///   - deskMode: laptop pose: panes on the upright half, controls on the flat half.
    ///   - barOnFarSide: put the bar under the B side of a vertical fold (the selected pane's side).
    public static func compute(
        size: CGSize,
        safe: (top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat),
        fold: FoldGutter?,
        mode: PaneMode,
        deskMode: Bool,
        barOnFarSide: Bool = false,
        barHeight: CGFloat = barHeight,
        margin: CGFloat = margin,
        trailingToolbar: Bool = false,
        stripWidth: CGFloat = toolbarStripWidth,
        ignoreTopSafeArea: Bool = false
    ) -> PhoneScreenLayout {
        // Duo with the controls in the trailing toolbar: panes run to the leading, top and
        // bottom edges of the safe area (the home indicator stays clear); a margin remains
        // only before the toolbar strip. No bar.
        let left = trailingToolbar ? safe.leading : safe.leading + margin
        let right = size.width - (trailingToolbar ? max(safe.trailing, stripWidth) : safe.trailing) - margin
        let top = trailingToolbar ? (ignoreTopSafeArea ? 0 : safe.top) : safe.top + margin
        let bottom = trailingToolbar ? size.height - safe.bottom : size.height - safe.bottom - margin
        let fullWidth = max(right - left, 0)

        // Desk mode: the fold must be horizontal so there is an upright half above it.
        if deskMode, mode == .inner, let fold, !fold.primaryIsHorizontal {
            let foldStart = fold.position - fold.thickness / 2
            let foldEnd = fold.position + fold.thickness / 2
            // With the status items handled by the caller (`ignoreTopSafeArea`), the upright half
            // runs to the side edges like the unfolded layout. Its top stays below the status
            // band, so every pane in the top row starts at the same height (the status sits over
            // the trailing corner, and pushing only that pane down left the row ragged).
            let uLeft = ignoreTopSafeArea ? safe.leading : left
            let uRight = ignoreTopSafeArea ? size.width - safe.trailing : right
            let uTop = ignoreTopSafeArea ? safe.top : top
            let upright = CGRect(x: uLeft, y: uTop, width: max(uRight - uLeft, 0), height: max(foldStart - margin - uTop, 0))
            let flat = CGRect(x: left, y: foldEnd + margin, width: fullWidth, height: max(bottom - foldEnd - margin, 0))
            return PhoneScreenLayout(
                workspace: upright, bar: nil, deck: flat, fold: nil,
                primaryIsHorizontal: upright.width >= upright.height
            )
        }

        let barTop = bottom - barHeight
        let workspaceBottom = trailingToolbar ? bottom : barTop - margin
        var workspace = CGRect(x: left, y: top, width: fullWidth, height: max(workspaceBottom - top, 0))

        var barX = left
        var barWidth = min(fullWidth, maxBarWidth)
        let primaryIsHorizontal: Bool
        var localFold: FoldGutter?

        if mode == .inner {
            let resolved = fold ?? FoldGutter.centered(in: size)
            primaryIsHorizontal = resolved.primaryIsHorizontal
            localFold = FoldGutter(
                primaryIsHorizontal: resolved.primaryIsHorizontal,
                position: resolved.position - (resolved.primaryIsHorizontal ? workspace.minX : workspace.minY),
                thickness: resolved.thickness,
                isActive: resolved.isActive
            )
            if resolved.primaryIsHorizontal && resolved.isActive {
                // Vertical fold, device partially open: keep the bar on one side of it. With
                // the fold inactive (flat, or no fold) the whole width is usable.
                let gutterStart = resolved.position - max(resolved.thickness, PaneFrameCalculator.defaultSpacing) / 2
                let gutterEnd = resolved.position + max(resolved.thickness, PaneFrameCalculator.defaultSpacing) / 2
                if barOnFarSide {
                    barX = gutterEnd + margin
                    barWidth = min(right - barX, maxBarWidth)
                } else {
                    barX = left
                    barWidth = min(gutterStart - margin - left, maxBarWidth)
                }
            } else {
                barX = left + (fullWidth - barWidth) / 2
            }
        } else {
            primaryIsHorizontal = size.width > size.height
            barX = left + (fullWidth - barWidth) / 2
        }

        workspace.size.width = max(workspace.width, 0)
        let bar: CGRect? = trailingToolbar ? nil : CGRect(x: barX, y: barTop, width: max(barWidth, 0), height: barHeight)
        return PhoneScreenLayout(workspace: workspace, bar: bar, deck: nil, fold: localFold, primaryIsHorizontal: primaryIsHorizontal)
    }
}
