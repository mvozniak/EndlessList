import Combine
import Foundation

public final class EndlessListController: ObservableObject {
    private var refreshHandler: ((PagedListRefreshStrategy) -> Void)?
    private var refreshAroundHandler: ((Int, PagedListRefreshStrategy) -> Void)?
    private var currentPageProvider: (() -> Int?)?

    @Published public private(set) var itemCount: Int?
    @Published public private(set) var totalPages: Int?
    @Published public private(set) var currentPage: Int?

    public init() {}

    public func refresh(strategy: PagedListRefreshStrategy = .window) {
        refreshHandler?(strategy)
    }

    public func refresh(around index: Int, strategy: PagedListRefreshStrategy = .window) {
        refreshAroundHandler?(index, strategy)
    }

    public var lastVisiblePageIndex: Int? {
        currentPageProvider?()
    }

    func bind(
        refresh: @escaping (PagedListRefreshStrategy) -> Void,
        refreshAround: @escaping (Int, PagedListRefreshStrategy) -> Void,
        currentPageProvider: @escaping () -> Int?
    ) {
        refreshHandler = refresh
        refreshAroundHandler = refreshAround
        self.currentPageProvider = currentPageProvider
    }

    func unbind() {
        refreshHandler = nil
        refreshAroundHandler = nil
        currentPageProvider = nil
    }

    func updateState(itemCount: Int?, totalPages: Int?, currentPage: Int?) {
        self.itemCount = itemCount
        self.totalPages = totalPages
        self.currentPage = currentPage
    }
}
