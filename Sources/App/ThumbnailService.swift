import AppKit
import QuickLookThumbnailing

final class ThumbnailService {
    static let shared = ThumbnailService()

    private let cache = NSCache<NSString, NSImage>()
    private var activeRequests: [String: QLThumbnailGenerator.Request] = [:]
    private let lock = NSLock()

    private init() { cache.countLimit = 800 }

    func thumbnail(for item: FileItem, size: CGFloat, scale: CGFloat, completion: @escaping (NSImage) -> Void) -> NSImage {
        let roundedSize = Int(size.rounded())
        let key = "\(item.identifier)|\(item.modificationDate.timeIntervalSince1970)|\(roundedSize)" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        let fallback = NSWorkspace.shared.icon(forFile: item.url.path)
        fallback.size = NSSize(width: size, height: size)
        guard !item.isDirectory else { return fallback }

        let request = QLThumbnailGenerator.Request(
            fileAt: item.url,
            size: NSSize(width: size, height: size),
            scale: scale,
            representationTypes: [.thumbnail, .icon]
        )
        lock.lock()
        activeRequests[item.identifier] = request
        lock.unlock()

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] representation, error in
            guard let self, let image = representation?.nsImage, error == nil else { return }
            self.cache.setObject(image, forKey: key)
            self.lock.lock()
            self.activeRequests.removeValue(forKey: item.identifier)
            self.lock.unlock()
            DispatchQueue.main.async { completion(image) }
        }
        return fallback
    }

    func cancelAll() {
        lock.lock()
        let requests = Array(activeRequests.values)
        activeRequests.removeAll()
        lock.unlock()
        requests.forEach { QLThumbnailGenerator.shared.cancel($0) }
    }
}

