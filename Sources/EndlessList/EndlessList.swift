import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

public struct EndlessList<
    Item,
    ItemView: View,
    PlaceholderView: View,
    HeaderView: View,
    FooterView: View
>: View {
    private let scrollCoordinateSpace = "EndlessListScrollSpace"

    @StateObject private var viewModel: EndlessListViewModel<Item>

    private let itemHeight: CGFloat
    private let rowSpacing: CGFloat
    private let verticalPadding: CGFloat
    private let horizontalPadding: CGFloat
    private let backgroundColor: Color
    private let controller: EndlessListController?

    private let itemViewBuilder: (Item) -> ItemView
    private let placeholderViewBuilder: (Int) -> PlaceholderView
    private let headerViewBuilder: () -> HeaderView
    private let footerViewBuilder: () -> FooterView

    public init(
        pageSize: Int,
        prefetchRadius: Int = 1,
        itemHeight: CGFloat,
        rowSpacing: CGFloat = 12,
        verticalPadding: CGFloat = 24,
        horizontalPadding: CGFloat = 16,
        backgroundColor: Color? = nil,
        controller: EndlessListController? = nil,
        fetchPage: @escaping (Int, Int) async throws -> PagedListPage<Item>,
        @ViewBuilder header: @escaping () -> HeaderView = { EmptyView() },
        @ViewBuilder itemView: @escaping (Item) -> ItemView,
        @ViewBuilder placeholderView: @escaping (Int) -> PlaceholderView,
        @ViewBuilder footer: @escaping () -> FooterView = { EmptyView() }
    ) {
        let configuration = EndlessListViewModel<Item>.Configuration(
            pageSize: pageSize,
            prefetchRadius: prefetchRadius
        )
        _viewModel = StateObject(wrappedValue: EndlessListViewModel(configuration: configuration, fetchPage: fetchPage))
        self.itemHeight = itemHeight
        self.rowSpacing = rowSpacing
        self.verticalPadding = verticalPadding
        self.horizontalPadding = horizontalPadding
        self.backgroundColor = backgroundColor ?? Self.defaultBackgroundColor
        self.controller = controller
        self.itemViewBuilder = itemView
        self.placeholderViewBuilder = placeholderView
        self.headerViewBuilder = header
        self.footerViewBuilder = footer
    }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: rowSpacing) {
                    headerViewBuilder()

                    ForEach(Array(viewModel.pages.enumerated()), id: \.element.id) { index, _ in
                        PageSection(
                            items: viewModel.items(for: index),
                            itemHeight: itemHeight,
                            rowSpacing: rowSpacing,
                            itemViewBuilder: itemViewBuilder,
                            placeholderViewBuilder: placeholderViewBuilder
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            GeometryReader { geometry in
                                let frame = geometry.frame(in: .named(scrollCoordinateSpace))
                                let visibleHeight = proxy.size.height
                                let isVisible = frame.isVisible(inHeight: visibleHeight)
                                Color.clear.preference(
                                    key: VisiblePagePreferenceKey.self,
                                    value: isVisible ? Set([index]) : []
                                )
                            }
                        )
                    }

                    footerViewBuilder()
                }
                .padding(.vertical, verticalPadding)
                .padding(.horizontal, horizontalPadding)
            }
            .background(backgroundColor)
            .coordinateSpace(name: scrollCoordinateSpace)
            .scrollDisabledCompat(viewModel.isInitialLoading)
            .onPreferenceChange(VisiblePagePreferenceKey.self) { indices in
                viewModel.visiblePagesChanged(indices)
            }
            .onAppear {
                controller?.bind(
                    refresh: { strategy in
                        Task {
                            await viewModel.refreshCurrentWindow(strategy: strategy)
                        }
                    },
                    refreshAround: { index, strategy in
                        Task {
                            await viewModel.refreshWindow(around: index, strategy: strategy)
                        }
                    },
                    currentPageProvider: { viewModel.lastVisiblePageIndex }
                )
                viewModel.onAppear()
                updateControllerState()
            }
            .onDisappear {
                controller?.unbind()
            }
            .onChange(of: viewModel.totalCount) { _ in
                updateControllerState()
            }
            .onChange(of: viewModel.lastVisiblePageIndex) { _ in
                updateControllerState()
            }
        }
    }
}

private struct PageSection<Item, ItemView: View, PlaceholderView: View>: View {
    let items: [PagedListEntry<Item>]
    let itemHeight: CGFloat
    let rowSpacing: CGFloat
    let itemViewBuilder: (Item) -> ItemView
    let placeholderViewBuilder: (Int) -> PlaceholderView

    var body: some View {
        VStack(alignment: .leading, spacing: rowSpacing) {
            ForEach(items) { entry in
                switch entry {
                case .loaded(let item, let index):
                    itemViewBuilder(item)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: itemHeight, alignment: .topLeading)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("loaded_item_\(index)")
                case .placeholder(let index):
                    placeholderViewBuilder(index)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: itemHeight, alignment: .topLeading)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("placeholder_item_\(index)")
                }
            }
        }
    }
}

private struct VisiblePagePreferenceKey: PreferenceKey {
    static var defaultValue: Set<Int> { [] }

    static func reduce(value: inout Set<Int>, nextValue: () -> Set<Int>) {
        value.formUnion(nextValue())
    }
}

private extension CGRect {
    func isVisible(inHeight height: CGFloat) -> Bool {
        guard height > 0 else { return false }
        return maxY >= 0 && minY <= height
    }
}

private extension EndlessList {
    static var defaultBackgroundColor: Color {
        #if canImport(UIKit)
        return Color(uiColor: .systemGroupedBackground)
        #elseif canImport(AppKit)
        if #available(macOS 12.0, *) {
            return Color(nsColor: .windowBackgroundColor)
        } else {
            return Color(NSColor.windowBackgroundColor)
        }
        #else
        return Color.gray
        #endif
    }

    @MainActor
    func updateControllerState() {
        guard let controller else { return }
        controller.updateState(
            itemCount: viewModel.totalCount,
            totalPages: viewModel.totalPages,
            currentPage: viewModel.lastVisiblePageIndex
        )
    }
}

private extension View {
    @ViewBuilder
    func scrollDisabledCompat(_ disabled: Bool) -> some View {
        if #available(iOS 16.0, macOS 13.0, visionOS 1.0, tvOS 16.0, *) {
            scrollDisabled(disabled)
        } else {
            self
        }
    }
}
