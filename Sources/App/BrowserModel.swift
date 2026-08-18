import Foundation

@MainActor
final class BrowserModel {
    enum SortKey: String { case name, modificationDate, size, kind }

    private(set) var currentURL = FileManager.default.homeDirectoryForCurrentUser
    private(set) var items: [FileItem] = []
    private var backStack: [URL] = []
    private var forwardStack: [URL] = []
    var sortKey: SortKey = .name
    var ascending = true

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    func start() async throws { try await load(FileManager.default.homeDirectoryForCurrentUser, recordingHistory: false) }

    func navigate(to url: URL) async throws {
        guard url != currentURL else { return }
        backStack.append(currentURL)
        forwardStack.removeAll()
        try await load(url, recordingHistory: false)
    }

    func goBack() async throws {
        guard let url = backStack.popLast() else { return }
        forwardStack.append(currentURL)
        try await load(url, recordingHistory: false)
    }

    func goForward() async throws {
        guard let url = forwardStack.popLast() else { return }
        backStack.append(currentURL)
        try await load(url, recordingHistory: false)
    }

    func goUp() async throws {
        let parent = currentURL.deletingLastPathComponent()
        if parent != currentURL { try await navigate(to: parent) }
    }

    func sort() {
        items.sort { left, right in
            if left.isDirectory != right.isDirectory { return left.isDirectory }
            let comparison: ComparisonResult
            switch sortKey {
            case .name:
                comparison = left.name.localizedStandardCompare(right.name)
            case .modificationDate:
                comparison = left.modificationDate == right.modificationDate ? left.name.localizedStandardCompare(right.name) : (left.modificationDate < right.modificationDate ? .orderedAscending : .orderedDescending)
            case .size:
                comparison = left.size == right.size ? left.name.localizedStandardCompare(right.name) : (left.size < right.size ? .orderedAscending : .orderedDescending)
            case .kind:
                let kindComparison = left.typeDescription.localizedStandardCompare(right.typeDescription)
                comparison = kindComparison == .orderedSame ? left.name.localizedStandardCompare(right.name) : kindComparison
            }
            return ascending ? comparison == .orderedAscending : comparison == .orderedDescending
        }
    }

    private func load(_ url: URL, recordingHistory: Bool) async throws {
        let loaded: [FileItem] = try await Task.detached(priority: .userInitiated) {
            let urls = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .contentTypeKey],
                options: [.skipsHiddenFiles]
            )
            return urls.compactMap { try? FileItem(url: $0) }
        }.value
        currentURL = url
        items = loaded
        sort()
    }
}
