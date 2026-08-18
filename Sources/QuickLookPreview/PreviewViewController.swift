import AppKit
import QuickLookUI
import MediaCore

final class PreviewViewController: NSViewController, QLPreviewingController {
    private let playerController = VideoPlayerViewController()

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 900, height: 560))
        addChild(playerController)
        let playerView = playerController.view
        playerView.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(playerView)
        NSLayoutConstraint.activate([
            playerView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            playerView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            playerView.topAnchor.constraint(equalTo: root.topAnchor),
            playerView.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        ])
        self.view = root
        preferredContentSize = NSSize(width: 900, height: 560)
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        do {
            try playerController.load(url: url, autoplay: true)
            handler(nil)
        } catch {
            playerController.show(error: error.localizedDescription)
            handler(nil)
        }
    }

    deinit { playerController.stop() }
}
