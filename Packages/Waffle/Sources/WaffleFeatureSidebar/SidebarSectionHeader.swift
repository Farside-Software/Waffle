//
//  SidebarSectionHeader.swift
//  WaffleFeatureSidebar
//
//  A reusable header component for sidebar sections (Bookmarks, Presets, etc.)
//

#if os(iOS)
import SwiftUI
import WaffleDesignSystem

struct SidebarSectionHeader: View {
    let title: LocalizedStringKey
    let icon: String
    let primaryAction: (label: LocalizedStringKey, icon: String, action: () -> Void)
    let secondaryAction: (label: LocalizedStringKey, icon: String, action: () -> Void)

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility text sizes the title gets the whole line (wrapping, never truncating)
        // and New sits under it; the glyph tile and the button keep their size.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout())
        layout {
            Group {
                WaffleSymbolTile(systemImage: icon, side: 40)
                Text(title)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.6)
            }
            .font(.system(.title2, design: .rounded, weight: .bold))

            if !typeSize.isAccessibilitySize { Spacer() }

            Menu {
                Button(primaryAction.label, systemImage: primaryAction.icon) { primaryAction.action() }
                Button(secondaryAction.label, systemImage: secondaryAction.icon) { secondaryAction.action() }
            } label: {
                Label("New", systemImage: "plus")
                    .lineLimit(1)
                    .fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .menuStyle(.button)
            .buttonStyle(.waffleSecondary)
        }
        .padding(10)
        .padding(.horizontal, 10)
    }
}

struct BookmarksHeaderView: View {
    var onQuickSaveCurrent: () -> Void
    var onSaveAs: () -> Void

    var body: some View {
        SidebarSectionHeader(
            title: "Bookmarks",
            icon: "bookmark.fill",
            primaryAction: (label: "Save As…", icon: "square.and.pencil", action: onSaveAs),
            secondaryAction: (label: "Quick Save", icon: "square.and.arrow.down.fill", action: onQuickSaveCurrent)
        )
    }
}

struct PresetsHeaderView: View {
    var onQuickSave: () -> Void
    var onSaveAs: () -> Void

    var body: some View {
        SidebarSectionHeader(
            title: "Presets",
            icon: "square.grid.3x3.fill",
            primaryAction: (label: "Quick Save", icon: "square.and.arrow.down.fill", action: onQuickSave),
            secondaryAction: (label: "Save As…", icon: "square.and.pencil", action: onSaveAs)
        )
    }
}
#endif
