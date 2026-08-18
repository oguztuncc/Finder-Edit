import AppKit

private final class SpaceClosingWindow: NSWindow {
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49 || event.keyCode == 53 {
            close()
        } else {
            super.keyDown(with: event)
        }
    }
}

public final class VideoPreviewWindowController: NSWindowController, NSWindowDelegate {
    public let playerViewController = VideoPlayerViewController()
    public var onClose: (() -> Void)?

    public convenience init(url: URL) {
        let window = SpaceClosingWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 570),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        self.init(window: window)
        window.title = url.lastPathComponent
        window.contentViewController = playerViewController
        window.minSize = NSSize(width: 520, height: 340)
        window.center()
        window.delegate = self
        do {
            try playerViewController.load(url: url, autoplay: true)
        } catch {
            playerViewController.show(error: error.localizedDescription)
        }
    }

    public func windowWillClose(_ notification: Notification) {
        playerViewController.stop()
        onClose?()
    }
}
