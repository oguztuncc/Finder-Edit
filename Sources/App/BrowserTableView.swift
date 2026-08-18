import AppKit

final class BrowserTableView: NSTableView {
    var onSpace: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49 {
            onSpace?()
            return
        }
        super.keyDown(with: event)
    }
}

final class NameCellView: NSTableCellView {
    let thumbnailView = NSImageView()
    let nameLabel = NSTextField(labelWithString: "")
    private var sizeConstraint: NSLayoutConstraint!

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(thumbnailView)
        addSubview(nameLabel)
        sizeConstraint = thumbnailView.widthAnchor.constraint(equalToConstant: 96)
        NSLayoutConstraint.activate([
            thumbnailView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            thumbnailView.centerYAnchor.constraint(equalTo: centerYAnchor),
            sizeConstraint,
            thumbnailView.heightAnchor.constraint(equalTo: thumbnailView.widthAnchor),
            nameLabel.leadingAnchor.constraint(equalTo: thumbnailView.trailingAnchor, constant: 10),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        imageView = thumbnailView
        textField = nameLabel
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setThumbnailSize(_ size: CGFloat) { sizeConstraint.constant = size }
}

