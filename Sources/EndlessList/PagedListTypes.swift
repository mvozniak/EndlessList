import Foundation

public struct PagedListPage<Item> {
    public let pageIndex: Int
    public let items: [Item]
    public let totalCount: Int

    public init(pageIndex: Int, items: [Item], totalCount: Int) {
        self.pageIndex = pageIndex
        self.items = items
        self.totalCount = totalCount
    }
}

public enum PagedListRefreshStrategy {
    case visiblePageOnly
    case window
}

struct PagedListPageState<Item>: Identifiable {
    let index: Int
    var range: Range<Int>
    var items: [Item]
    var isLoading: Bool

    init(index: Int, range: Range<Int>, items: [Item] = [], isLoading: Bool = false) {
        self.index = index
        self.range = range
        self.items = items
        self.isLoading = isLoading
    }

    var id: Int { index }
    var isLoaded: Bool { !items.isEmpty }
}

enum PagedListEntry<Item>: Identifiable {
    case loaded(item: Item, globalIndex: Int)
    case placeholder(globalIndex: Int)

    var id: Int {
        switch self {
        case .loaded(_, let globalIndex):
            return globalIndex
        case .placeholder(let globalIndex):
            return globalIndex
        }
    }
}

extension PagedListEntry {
    var item: Item? {
        switch self {
        case .loaded(let item, _):
            return item
        case .placeholder:
            return nil
        }
    }
}
