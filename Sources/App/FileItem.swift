import AppKit
import UniformTypeIdentifiers

struct FileItem: Hashable {
    let url: URL
    let isDirectory: Bool
    let isSymbolicLink: Bool
    let size: Int64
    let modificationDate: Date
    let typeDescription: String

    var name: String { url.lastPathComponent }
    var identifier: String { url.path }

    init(url: URL) throws {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey, .contentTypeKey, .localizedTypeDescriptionKey]
        let values = try url.resourceValues(forKeys: keys)
        self.url = url
        self.isDirectory = values.isDirectory ?? false
        self.isSymbolicLink = values.isSymbolicLink ?? false
        self.size = Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        self.modificationDate = values.contentModificationDate ?? .distantPast
        self.typeDescription = values.localizedTypeDescription ?? (values.contentType?.localizedDescription ?? (self.isDirectory ? "Klasör" : "Dosya"))
    }

    static func isVideo(_ url: URL) -> Bool {
        let extensions = ["mkv", "mp4", "mov", "avi", "webm", "flv", "m4v", "mpeg", "mpg", "ts", "mts", "m2ts", "wmv", "ogv"]
        return extensions.contains(url.pathExtension.lowercased())
    }
}

