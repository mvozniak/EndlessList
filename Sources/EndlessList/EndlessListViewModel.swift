import Combine
import Foundation

@MainActor
final class EndlessListViewModel<Item>: ObservableObject {

    struct Configuration {
        let pageSize: Int
        let prefetchRadius: Int

        static var `default`: Configuration {
            Configuration(pageSize: 20, prefetchRadius: 1)
        }
    }

    typealias FetchPage = (Int, Int) async throws -> PagedListPage<Item>

    @Published private(set) var pages: [PagedListPageState<Item>] = []
    @Published private(set) var isInitialLoading = false
    @Published private(set) var totalCount: Int?
    @Published private(set) var lastVisiblePageIndex: Int?

    private let configuration: Configuration
    private let fetchPageClosure: FetchPage

    private var loadingPages: Set<Int> = []

    init(configuration: Configuration = .default, fetchPage: @escaping FetchPage) {
        self.configuration = configuration
        self.fetchPageClosure = fetchPage
    }

    var totalItemCount: Int {
        totalCount ?? (pages.first?.range.count ?? 0)
    }

    var totalPages: Int? {
        guard let totalCount, configuration.pageSize > 0 else { return nil }
        return Int(ceil(Double(totalCount) / Double(configuration.pageSize)))
    }

    func onAppear() {
        guard !isInitialLoading, pages.isEmpty else { return }
        if pages.isEmpty {
            let placeholderRange = 0..<configuration.pageSize
            pages = [PagedListPageState(index: 0, range: placeholderRange, items: [], isLoading: true)]
        }
        isInitialLoading = true
        lastVisiblePageIndex = 0
        Task {
            await loadPages(around: 0, strategy: .visiblePageOnly)
        }
    }

    func visiblePagesChanged(_ indices: Set<Int>) {
        guard !indices.isEmpty else { return }
        let sorted = indices.sorted()
        guard let target = sorted.first else { return }
        lastVisiblePageIndex = target
        Task {
            await loadPages(around: target, strategy: .visiblePageOnly)
        }
    }

    func items(for pageIndex: Int) -> [PagedListEntry<Item>] {
        guard pageIndex < pages.count else { return [] }
        let page = pages[pageIndex]
        if page.isLoaded {
            return page.items.enumerated().map { offset, item in
                PagedListEntry.loaded(item: item, globalIndex: page.range.lowerBound + offset)
            }
        } else {
            return page.range.map { PagedListEntry.placeholder(globalIndex: $0) }
        }
    }

    func refreshCurrentWindow(strategy: PagedListRefreshStrategy = .window) async {
        guard let index = lastVisiblePageIndex else { return }
        await refreshWindow(around: index, strategy: strategy)
    }

    func refreshWindow(around index: Int, strategy: PagedListRefreshStrategy = .window) async {
        await loadPages(around: index, strategy: strategy)
    }

    private func loadPages(around index: Int, strategy: PagedListRefreshStrategy) async {
        let radius = configuration.prefetchRadius
        let lower = max(0, index - radius)
        let upper = index + radius

        let allowRefreshIndices: Set<Int>
        switch strategy {
        case .visiblePageOnly:
            allowRefreshIndices = [index]
        case .window:
            allowRefreshIndices = Set(lower...upper)
        }

        for pageIndex in lower...upper {
            let shouldRefresh = allowRefreshIndices.contains(pageIndex)
            await fetchPage(index: pageIndex, allowRefresh: shouldRefresh)
        }
    }

    private func fetchPage(index: Int, allowRefresh: Bool) async {
        guard index >= 0 else { return }

        if let totalCount {
            let pageSize = configuration.pageSize
            let totalPages = Int(ceil(Double(totalCount) / Double(pageSize)))
            if totalPages == 0 || index >= totalPages {
                return
            }
        }

        if loadingPages.contains(index) { return }

        if let page = pages[safe: index], page.isLoaded, !allowRefresh {
            return
        }

        if var page = pages[safe: index], !page.isLoaded {
            page.isLoading = true
            pages[index] = page
        }

        loadingPages.insert(index)
        defer { loadingPages.remove(index) }

        do {
            let response = try await fetchPageClosure(index, configuration.pageSize)
            integrate(response: response)
        } catch {
            // Leave the page marked as not loaded so it can retry later.
        }
    }

    private func integrate(response: PagedListPage<Item>) {
        isInitialLoading = false

        if totalCount != response.totalCount {
            totalCount = response.totalCount
            configurePages(totalCount: response.totalCount)
        } else if totalCount == nil {
            totalCount = response.totalCount
            configurePages(totalCount: response.totalCount)
        }

        guard response.pageIndex < pages.count else {
            return
        }

        var page = pages[response.pageIndex]
        page.items = response.items
        page.isLoading = false
        pages[response.pageIndex] = page
    }

    private func configurePages(totalCount: Int) {
        guard totalCount > 0 else {
            pages = []
            return
        }

        let pageSize = configuration.pageSize
        let totalPages = Int(ceil(Double(totalCount) / Double(pageSize)))

        var newPages: [PagedListPageState<Item>] = []
        newPages.reserveCapacity(totalPages)

        for index in 0..<totalPages {
            let start = index * pageSize
            let end = min(start + pageSize, totalCount)
            let range = start..<end

            if var existing = pages[safe: index] {
                existing.range = range
                newPages.append(existing)
            } else {
                newPages.append(PagedListPageState(index: index, range: range))
            }
        }

        pages = newPages
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        guard index >= 0 && index < count else { return nil }
        return self[index]
    }
}
