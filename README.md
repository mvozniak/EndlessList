# EndlessList

Declarative SwiftUI building blocks for paginated, infinitely scrolling lists.

## Overview

`EndlessList` wraps a paging engine in a reusable SwiftUI view. It keeps scrolling smooth by coordinating prefetching, placeholder rendering, and external refresh triggers. Pair it with `EndlessListController` when you need to observe loading state or kick off manual refreshes from outside the view tree.

## Features

- `EndlessList` SwiftUI view for data sets of any size.
- `EndlessListController` exposes refresh functionality plus published list metrics (`itemCount`, `totalPages`, `currentPage`).
- Placeholder, header, and footer builders for custom loading and framing UI.
- Cross-platform defaults for iOS, macOS, and visionOS.

## Configuration

Initializer parameters let you tune pagination and layout:

- `pageSize`: The number of items the data source should return per page.
- `prefetchRadius`: How many pages beyond the visible window to queue for loading (default `1`).
- `itemHeight`: Fixed height applied to both loaded items and placeholders.
- `rowSpacing`, `verticalPadding`, `horizontalPadding`: Layout controls for the underlying `LazyVStack`.
- `controller`: Optional `EndlessListController` for issuing refreshes and observing list metrics.
- `fetchPage`: Async closure `(Int, Int) async throws -> PagedListPage<Item>` providing items for a given page index and page size.
- Builder closures (`header`, `itemView`, `placeholderView`, `footer`) for composing your row and framing views.

## Requirements

- Swift 6.2 or newer (see the package manifest).
- iOS 16.0+, macOS 11.0+, visionOS 1.0+, tvOS 16.0+.
- Xcode 16 or newer recommended.

## Installation

### Swift Package Manager

Add **EndlessList** to the `dependencies` array in your `Package.swift`:

```swift
.package(url: "https://github.com/mvozniak/EndlessList.git", from: "0.1.0")
```

Then add the product to the targets that need it:

```swift
.target(
    name: "YourApp",
    dependencies: [
        .product(name: "EndlessList", package: "EndlessList")
    ]
)
```

## Usage

### Basic Example

```swift
import SwiftUI
import Foundation
import EndlessList

struct ContentView: View {
    @StateObject private var controller = EndlessListController()

    var body: some View {
        EndlessList(
            pageSize: 20,
            itemHeight: 52,
            controller: controller,
            fetchPage: loadUsers,
            header: {
                Text(controller.itemCount.map { "Users (\($0))" } ?? "Users")
                    .font(.title2)
                    .padding(.bottom, 8)
            },
            itemView: { user in
                HStack {
                    Text(user.name)
                        .font(.headline)
                    Spacer()
                    Text("\(user.age)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            },
            placeholderView: { _ in
                HStack {
                    Text("Grace")
                        .font(.headline)
                    Spacer()
                    Text("70")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .redacted(reason: .placeholder)
            }
        )
        .padding()
    }

    private func loadUsers(pageIndex: Int, pageSize: Int) async throws -> PagedListPage<User> {
        try await Task.sleep(nanoseconds: 1_500_000_000)
        let names = ["Ada", "Grace", "Alan", "Edsger", "Barbara"]
        let users = (0..<pageSize).map { _ in User(id: UUID(), name: names.randomElement()!, age: Int.random(in: 18...70)) }
        return PagedListPage(pageIndex: pageIndex, items: users, totalCount: 5000)
    }
}

struct User: Identifiable {
    let id: UUID
    let name: String
    let age: Int
}

```

## Controller Output

`EndlessListController` is an `ObservableObject` you can store in SwiftUI state. Besides `refresh` methods, it now publishes:

- `itemCount`: The total number of items reported by the data source (if known).
- `totalPages`: Total number of pages implied by the current `pageSize` and `itemCount`.
- `currentPage`: Zero-based index of the most recently visible page.

Bind to these properties to drive auxiliary UI (progress indicators, analytics, badges, etc.).

## License

MIT License – see [LICENSE](LICENSE) for details.
