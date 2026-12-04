//
//  PhoneLayoutsView.swift
//  WaffleFeatureSidebar
//
//  The Layouts & Bookmarks list on iPhone and iPhone Duo: one list, saved layouts first, then
//  bookmarks. (The iPad keeps its two-section sidebar.) Every layout row has a visible
//  options button for rename, share, update and delete; the Syrup card for free users sits
//  after the layout they already saved, never above it.
//

#if os(iOS)
import SwiftUI
import WaffleCore
import WaffleDesignSystem

struct PhoneLayoutsView: View {
    var presets: [Preset]
    var hasAnyPresets: Bool
    var bookmarks: [Bookmark]
    var hasAnyBookmarks: Bool
    /// More layouts need Syrup (the free plan keeps one).
    var canSaveAnotherLayout: Bool
    var requestSyrup: () -> Void
    var onSaveOpenPanes: () -> Void
    var onSaveLayoutAs: () -> Void
    var applyPreset: (Preset) -> Void
    var updatePreset: (Preset) -> Void
    var onRename: (Preset) -> Void
    var onDeletePreset: (Preset) -> Void
    var onBookmarkCurrentPage: () -> Void
    var onSaveBookmarkAs: () -> Void
    var applyBookmark: (Bookmark) -> Void
    var onEditBookmark: (Bookmark) -> Void
    var onDeleteBookmark: (Bookmark) -> Void
    var onMoveBookmarks: ((IndexSet, Int) -> Void)?

    @Environment(\.duoPanelDense) private var dense
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The room under the list for the floating search field: its height plus the gap the system
    /// leaves below it, tracking the reader's text size like the field itself.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    /// The folded Duo keeps its 64 points; the unfolded panel's roomier field needs 96.
    private var searchFieldClearance: CGFloat { (dense ? 96 : 64) * (typeSize.isAccessibilitySize ? textScale : 1) }
    /// Row text is reading text: at accessibility sizes it wraps instead of truncating.
    private var singleLine: Int? { typeSize.isAccessibilitySize ? nil : 1 }

    var body: some View {
        List {
            Section {
                ForEach(presets) { preset in
                    layoutRow(preset)
                }
                if !hasAnyPresets {
                    emptyLayouts
                }
                if !canSaveAnotherLayout {
                    upsell
                }
            } header: {
                sectionHeader(title: "Layouts", icon: "rectangle.split.2x1.fill") {
                    Button(action: onSaveOpenPanes) {
                        Label("Save Open Panes", systemImage: "square.and.arrow.down.fill")
                    }
                    Button(action: onSaveLayoutAs) {
                        Label("Save As…", systemImage: "square.and.pencil")
                    }
                }
            }

            Section {
                if bookmarks.isEmpty {
                    Text(hasAnyBookmarks ? "No bookmarks match your search" : "No bookmarks yet. Use New to save the page you are on.")
                        .font(dense ? .body : .subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: dense ? 80 : nil, alignment: dense ? .center : .leading)
                        .multilineTextAlignment(dense ? .center : .leading)
                } else {
                    ForEach(bookmarks) { bookmark in
                        bookmarkRow(bookmark)
                    }
                    .onMove { from, to in onMoveBookmarks?(from, to) }
                    .moveDisabled(onMoveBookmarks == nil)
                }
            } header: {
                sectionHeader(title: "Bookmarks", icon: "bookmark.fill") {
                    Button(action: onBookmarkCurrentPage) {
                        Label("Bookmark This Page", systemImage: "square.and.arrow.down.fill")
                    }
                    Button(action: onSaveBookmarkAs) {
                        Label("Save As…", systemImage: "square.and.pencil")
                    }
                }
            }
        }
        // The floating search field sits over the bottom of the list: leave room so the last
        // row (or the Get Syrup button) can scroll clear of it. The system field grows with the
        // text size, so the clearance does too.
        .contentMargins(.bottom, searchFieldClearance, for: .scrollContent)
    }

    // MARK: - Headers

    private func sectionHeader<MenuItems: View>(
        title: LocalizedStringKey,
        icon: String,
        @ViewBuilder menu: () -> MenuItems
    ) -> some View {
        let titleLabel = Label {
            Text(title)
                .font(dense ? .title2.bold() : .title3.bold())
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(Color.waffleSecondary)
        }
        // Last resort at the largest text sizes: the glyph steps above the title so a long
        // title ("Bookmarks") wraps never mid-word.
        let stackedTitle = VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.waffleSecondary)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            Text(title)
                .font(dense ? .title2.bold() : .title3.bold())
                .foregroundStyle(.primary)
        }
        let newMenu = Menu {
            menu()
        } label: {
            Label("New", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .contentShape(Capsule())
        }
        // The accent gold is too light for text and glyphs on the list's white.
        .foregroundStyle(.primary)
        // At accessibility text sizes the title and New stack instead of wrapping per character.
        return ViewThatFits(in: .horizontal) {
            HStack {
                titleLabel
                Spacer()
                newMenu
            }
            VStack(alignment: .leading, spacing: 0) {
                titleLabel
                newMenu
            }
            VStack(alignment: .leading, spacing: 0) {
                stackedTitle
                newMenu
            }
        }
        .textCase(nil)
    }

    // MARK: - Layouts

    private func layoutName(_ preset: Preset) -> String {
        preset.name.isEmpty ? String(localized: "Untitled Layout") : preset.name
    }

    private func layoutRow(_ preset: Preset) -> some View {
        let sites = LayoutNaming.hostSummary(urls: preset.urls, paneCount: preset.paneCount)
        return HStack(spacing: 4) {
            Button {
                applyPreset(preset)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(layoutName(preset))
                        .font(dense ? .title3.weight(.semibold) : .headline)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .multilineTextAlignment(.leading)
                    if !sites.isEmpty {
                        Text(verbatim: sites)
                            .font(dense ? .body : .subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(singleLine)
                    }
                    paneCountLabel(preset)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens this layout"))

            Menu {
                Button { applyPreset(preset) } label: {
                    Label("Open Layout", systemImage: "arrow.right")
                }
                Button { onRename(preset) } label: {
                    Label("Rename", systemImage: "pencil")
                }
                Button { updatePreset(preset) } label: {
                    Label("Update with Open Panes", systemImage: "square.and.arrow.down")
                }
                ShareLink(
                    item: PresetShare.text(for: preset),
                    subject: Text(layoutName(preset))
                ) {
                    Label("Share Layout", systemImage: "square.and.arrow.up")
                }
                Button(role: .destructive) { onDeletePreset(preset) } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            .accessibilityLabel(Text("Layout options"))
        }
        .padding(.vertical, dense ? 10 : 0)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) { onDeletePreset(preset) } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { onRename(preset) } label: {
                Label("Rename", systemImage: "pencil")
            }
            .tint(.blue)
        }
    }

    private func paneCountLabel(_ preset: Preset) -> some View {
        let count = max(preset.paneCount, 1)
        return Label {
            if count == 1 {
                Text("1 pane")
            } else {
                Text("\(count) panes")
            }
        } icon: {
            Image(systemName: count == 1 ? "rectangle" : "rectangle.split.1x2")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var emptyLayouts: some View {
        VStack(spacing: dense ? 14 : 10) {
            Image(systemName: "rectangle.split.2x1")
                .font(.system(size: dense ? 52 : 32, weight: .regular))
                .foregroundStyle(.secondary)
            Text("No saved layouts yet")
                .font(dense ? .title3.weight(.semibold) : .headline)
            Text("Save your open panes as a layout to bring them all back with one tap.")
                .font(dense ? .body : .subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: dense ? 150 : nil, alignment: .center)
        .padding(.vertical, dense ? 16 : 16)
    }

    private var upsell: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("One Free Layout", systemImage: "drop.fill")
                .font(.headline)
                .tint(.waffleTertiary)
            Text("Your free layout is saved. Syrup lets you save as many as you like.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Get Syrup") { requestSyrup() }
                .buttonStyle(.wafflePrimary)
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Bookmarks

    private func bookmarkRow(_ bookmark: Bookmark) -> some View {
        Button {
            applyBookmark(bookmark)
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(bookmark.title.isEmpty ? bookmark.urlString : bookmark.title)
                        .font(dense ? .title3 : .body)
                        .bold()
                        .lineLimit(singleLine)
                    Text(bookmark.urlString)
                        .font(dense ? .subheadline : .caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(singleLine)
                }
                Spacer()
                Image(systemName: "arrow.turn.down.right")
                    .bold()
                    .foregroundStyle(Color.primary)
            }
            .frame(minHeight: dense ? 64 : 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(String(localized: "Open in Selected Pane")) { applyBookmark(bookmark) }
            Button(String(localized: "Edit")) { onEditBookmark(bookmark) }
            Button(role: .destructive) { onDeleteBookmark(bookmark) } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) { onDeleteBookmark(bookmark) } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { onEditBookmark(bookmark) } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.blue)
        }
    }
}
#endif
