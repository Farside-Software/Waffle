//
//  SyrupView.swift
//  WaffleFeatureSyrup
//
//  The Syrup purchase sheet. Takes the `StoreManager` directly (it is already an
//  @Observable presentation-ready object); purchase/close outcomes flow out via closures.
//

#if os(iOS)
import SwiftUI
import WaffleCore
import WaffleDesignSystem
import WaffleServices

public struct SyrupView: View {
    private let store: StoreManager
    private let onPurchased: (() -> Void)?
    private let onClose: (() -> Void)?
    /// Set on iPhone and iPhone Duo: lists what Syrup unlocks there instead of the iPad grid features.
    private let phonePitch: SyrupPitch?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.duoPanelDense) private var dense
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The Duo panel's title size, scaled with the reader's text size like the large title it replaces.
    @ScaledMetric(relativeTo: .largeTitle) private var denseTitleSize: CGFloat = 38
    /// The unfolded Duo's panel at large text: the pitch loses its second paragraph and Buy and
    /// Restore sit side by side, so the 'Always free' card is not cut by the pinned buy area.
    private var tightPanel: Bool { dense && typeSize >= .xxLarge }

    public init(store: StoreManager, phonePitch: SyrupPitch? = nil, onPurchased: (() -> Void)? = nil, onClose: (() -> Void)? = nil) {
        self.store = store
        self.phonePitch = phonePitch
        self.onPurchased = onPurchased
        self.onClose = onClose
    }

    public var body: some View {
        if let phonePitch {
            phoneBody(phonePitch)
        } else {
            padBody
        }
    }

    // MARK: - iPad and Mac (unchanged layout)

    private var padBody: some View {
        // The close button and the price and buy buttons are pinned; only the pitch scrolls, so
        // Buy and Restore stay reachable in a short window.
        VStack(spacing: 0) {
            HStack {
                Spacer()
                closeButton
            }

            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 48))
                        // Dark brown vanishes on a dark sheet: the brand gold there.
                        .foregroundStyle(colorScheme == .dark ? Color.wafflePrimary : Color.waffleTertiary)

                    Text(verbatim: "Syrup")
                        .font(.largeTitle).bold()

                    Text("Waffle + Syrup, what could be better?")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Grids up to \(AppConfiguration.maxPremiumRows)×\(AppConfiguration.maxPremiumCols) (free is \(AppConfiguration.maxFreeRows)×\(AppConfiguration.maxFreeCols))", systemImage: "square.grid.3x3")
                        Label("Rearrange cells", systemImage: "arrow.left.arrow.right.square")
                        Label("Pop out cells into their own windows", systemImage: "rectangle.on.rectangle")
                        Label("Fullscreen a single cell", systemImage: "arrow.up.left.and.arrow.down.right.rectangle")
                        Label("Create and update Presets", systemImage: "square.and.arrow.down")
                        Label("Syrup is shared for free with your whole family", systemImage: "person.2")
                    }
                    .labelStyle(AlignedIconLabelStyle(iconSize: 22, iconWidth: 40, iconColor: .secondary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .waffleCard()

                    Text("Syrup is a one-time purchase. Use Family Sharing to share Syrup with family.  ")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    if typeSize.isAccessibilitySize {
                        padBuyArea
                    }
                }
                .padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)

            if !typeSize.isAccessibilitySize {
                padBuyArea.padding(.top, 10)
            }
        }
        .padding()
        .frame(minWidth: 420, minHeight: 520)
    }

    /// The price, any error and the buy buttons. Pinned under the pitch normally; at accessibility
    /// text sizes it moves into the scrolling pitch so the price and buttons are never squeezed or truncated.
    private var padBuyArea: some View {
        VStack(spacing: 10) {
            if let price = store.product?.displayPrice {
                Text("Only \(price). One time. No subscription!")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Loading price…")
                    .font(.headline)
            }

            if let msg = store.errorMessage {
                Text(msg)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            purchaseButtons
        }
        .multilineTextAlignment(.center)
    }

    private var purchaseButtons: some View {
        let layout = tightPanel ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 12))
        return layout {
            Button {
                Task {
                    let ok = await store.purchase()
                    if ok {
                        onPurchased?()
                    }
                }
            } label: {
                HStack {
                    if store.isLoading && !store.isRestoring { ProgressView() }
                    Text("Buy Syrup")
                        .bold()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .buttonStyle(.wafflePrimary)
            .disabled(store.isLoading || store.product == nil)

            Button {
                Task {
                    // Only a real restore closes the sheet; otherwise the store's inline message
                    // (nothing to restore, or the failure) stays visible above the buttons.
                    if await store.restore() == .restored {
                        onPurchased?()
                    }
                }
            } label: {
                HStack {
                    if store.isRestoring { ProgressView() }
                    Text("Restore Purchases")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .buttonStyle(.waffleSecondary)
            .disabled(store.isLoading)
        }
    }

    // MARK: - iPhone and iPhone Duo sheet

    /// The close button and the price and buy buttons are pinned outside the scrolling pitch,
    /// so Buy and Restore are always reachable however short the display or large the text.
    private func phoneBody(_ pitch: SyrupPitch) -> some View {
        VStack(spacing: 0) {
            // At accessibility sizes the close button keeps its own row. Otherwise it floats over the
            // pitch's top corner (the title is centred, far from it) so the row's 44 points go to the
            // pitch: on the folded Duo that is what keeps the footer line above the buy area.
            if typeSize.isAccessibilitySize {
                HStack {
                    Spacer()
                    closeButton
                }
            }

            // On a tall screen the pitch would sit at the top with a dead band above the pinned
            // buy area. The scroll content is at least as tall as the viewport and spreads its
            // slack evenly between the sections; where it is taller (small phones, large
            // text) the spacers collapse to their minimum and it scrolls as before.
            GeometryReader { viewport in
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)

                        // Drop and name share a line: the pitch is shorter than it was, so on the
                        // unfolded Duo's side panel the "Always free" card is not cut off.
                        HStack(spacing: 10) {
                            Image(systemName: "drop.fill")
                                .font(.system(size: dense ? 40 : 34))
                                // Dark brown vanishes on a dark sheet: the brand gold there.
                                .foregroundStyle(colorScheme == .dark ? Color.wafflePrimary : Color.waffleTertiary)
                                .accessibilityHidden(true)
                            Text(verbatim: "Syrup")
                                .font(dense ? .system(size: denseTitleSize, weight: .bold, design: .rounded) : .system(.largeTitle, design: .rounded, weight: .bold))
                        }

                        Spacer(minLength: 12)

                        Text(Self.lead(for: pitch.trigger))
                            .font(dense ? .title3.weight(.semibold) : .headline)
                            .multilineTextAlignment(.center)

                        Spacer(minLength: 12)

                        phoneFeatures(pitch)

                        Spacer(minLength: 16)

                        Text(LocalizedStringKey("Syrup is a one-time purchase. With Family Sharing, your whole family can use it."))
                            .font(dense ? .subheadline : .footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        if typeSize.isAccessibilitySize {
                            phoneBuyArea.padding(.top, 16)
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.bottom, 8)
                    .frame(minHeight: viewport.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.visible)
            }

            if !typeSize.isAccessibilitySize {
                phoneBuyArea.padding(.top, 10)
            }
        }
        .overlay(alignment: .topTrailing) {
            if !typeSize.isAccessibilitySize { closeButton }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }

    private var closeButton: some View {
        Button {
            onClose?()
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.title2)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(Text("Close"))
        .accessibilityShowsLargeContentViewer {
            Label("Close", systemImage: "xmark.circle.fill")
        }
    }

    /// The price, any error and the buy buttons. They scale with the reader's text size like the rest
    /// of the sheet. Pinned under the pitch normally; at accessibility sizes they move into the
    /// scrolling pitch, so nothing is squeezed or truncated and Buy and Restore are a scroll away.
    private var phoneBuyArea: some View {
        VStack(spacing: 10) {
            // Never a hardcoded price: the live StoreKit price, or neutral wording.
            if let price = store.product?.displayPrice {
                Text("\(price), one time. No subscription.")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("A one-time purchase. No subscription.")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let msg = store.errorMessage {
                Text(msg)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            purchaseButtons
        }
        .multilineTextAlignment(.center)
    }

    // MARK: - iPhone and iPhone Duo

    private static func lead(for trigger: SyrupTrigger) -> LocalizedStringKey {
        switch trigger {
        case .general: "Get more from Waffle with Syrup"
        case .thirdPane: "Add a third pane with Syrup"
        case .secondLayout: "Save more layouts with Syrup"
        case .deskMode: "Use Desk Mode with Syrup"
        }
    }

    private func phoneFeatures(_ pitch: SyrupPitch) -> some View {
        VStack(spacing: dense ? 14 : 14) {
            VStack(alignment: .leading, spacing: dense ? 14 : 12) {
                ForEach(pitch.features, id: \.self) { feature in
                    phoneLabel(feature, device: pitch.device)
                        .fixedSize(horizontal: false, vertical: true)
                        .fontWeight(feature == pitch.leadFeature ? .semibold : .regular)
                }
            }
            .font(dense ? .body : .body)
            .labelStyle(AlignedIconLabelStyle(iconSize: dense ? 28 : 22, iconWidth: dense ? 48 : 40, iconColor: .secondary))
            .frame(maxWidth: .infinity, alignment: .leading)
            .waffleCard()

            // What else the purchase covers, on the other devices.
            if !tightPanel { Group {
                if pitch.device.isFoldable {
                    Text("Also unlocks Waffle on iPad: bigger grids, pop-out, fullscreen and rearranging")
                } else {
                    Text("Also unlocks Waffle on iPad and iPhone Duo: bigger grids, a third and fourth pane, Desk Mode")
                }
            }
            .font(dense ? .subheadline : .subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center) }

            // The free side, said plainly (and it fills the sheet honestly).
            Label("Always free: two panes, one saved layout, auto-refresh and content blocking", systemImage: "checkmark.circle")
                .font(dense ? .subheadline : .subheadline)
                .foregroundStyle(.secondary)
                .labelStyle(AlignedIconLabelStyle(iconSize: dense ? 28 : 22, iconWidth: dense ? 48 : 40, iconColor: .secondary))
                .frame(maxWidth: .infinity, alignment: .leading)
                .waffleCard()
        }
    }

    @ViewBuilder
    private func phoneLabel(_ feature: SyrupFeature, device: SyrupDevice) -> some View {
        switch feature {
        case .morePanes:
            if device.isInnerDisplay {
                Label("A third and fourth pane on this display", systemImage: "rectangle.split.2x2")
            } else {
                Label("A third and fourth pane when you unfold your iPhone Duo", systemImage: "rectangle.split.2x2")
            }
        case .unlimitedLayouts:
            Label("Unlimited saved layouts", systemImage: "square.and.arrow.down")
        case .deskMode:
            if device.isInnerDisplay {
                Label("Desk Mode when this display is half-folded", systemImage: "laptopcomputer")
            } else {
                Label("Desk Mode when your iPhone Duo is half-folded", systemImage: "laptopcomputer")
            }
        }
    }
}
#endif
