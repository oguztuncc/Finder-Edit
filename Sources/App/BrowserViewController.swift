import AppKit
import QuickLookUI
import MediaCore

@MainActor
final class BrowserViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    private let model = BrowserModel()
    private let tableView = BrowserTableView()
    private let pathLabel = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let backButton = NSButton()
    private let forwardButton = NSButton()
    private let upButton = NSButton()
    private var previewWindow: VideoPreviewWindowController?
    private var nativePreviewURL: URL?
    private var loadTask: Task<Void, Never>?

    private var thumbnailSize: CGFloat {
        didSet {
            thumbnailSize = min(192, max(32, thumbnailSize))
            UserDefaults.standard.set(Double(thumbnailSize), forKey: "ThumbnailSize")
            tableView.rowHeight = thumbnailSize + 12
            tableView.reloadData()
        }
    }

    init() {
        let saved = UserDefaults.standard.double(forKey: "ThumbnailSize")
        thumbnailSize = saved == 0 ? 96 : CGFloat(saved)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false

        configureButton(backButton, symbol: "chevron.left", label: "Geri", action: #selector(goBack))
        configureButton(forwardButton, symbol: "chevron.right", label: "İleri", action: #selector(goForward))
        configureButton(upButton, symbol: "chevron.up", label: "Üst klasör", action: #selector(goUp))
        let homeButton = NSButton(image: NSImage(systemSymbolName: "house", accessibilityDescription: "Home") ?? NSImage(), target: self, action: #selector(goHome))
        homeButton.bezelStyle = .texturedRounded
        let chooseButton = NSButton(title: "Klasör Aç…", target: self, action: #selector(chooseFolder))
        chooseButton.bezelStyle = .texturedRounded

        pathLabel.lineBreakMode = .byTruncatingMiddle
        pathLabel.font = .systemFont(ofSize: 13, weight: .medium)
        pathLabel.alignment = .center

        let toolbar = NSStackView(views: [backButton, forwardButton, upButton, homeButton, pathLabel, chooseButton])
        toolbar.orientation = .horizontal
        toolbar.alignment = .centerY
        toolbar.spacing = 8
        toolbar.edgeInsets = NSEdgeInsets(top: 10, left: 12, bottom: 8, right: 12)
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        pathLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        configureTable()
        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let smallIcon = NSImageView(image: NSImage(systemSymbolName: "photo", accessibilityDescription: "Küçük görsel") ?? NSImage())
        let largeIcon = NSImageView(image: NSImage(systemSymbolName: "photo.fill", accessibilityDescription: "Büyük görsel") ?? NSImage())
        let slider = NSSlider(value: Double(thumbnailSize), minValue: 32, maxValue: 192, target: self, action: #selector(changeThumbnailSize(_:)))
        slider.numberOfTickMarks = 6
        slider.allowsTickMarkValuesOnly = false
        slider.isContinuous = true
        slider.setAccessibilityLabel("Liste görsel boyutu")
        let bottom = NSStackView(views: [statusLabel, smallIcon, slider, largeIcon])
        bottom.orientation = .horizontal
        bottom.alignment = .centerY
        bottom.spacing = 8
        bottom.edgeInsets = NSEdgeInsets(top: 6, left: 12, bottom: 8, right: 12)
        bottom.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        slider.widthAnchor.constraint(equalToConstant: 180).isActive = true

        root.addSubview(toolbar)
        root.addSubview(scrollView)
        root.addSubview(bottom)
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: root.safeAreaLayoutGuide.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottom.topAnchor),
            bottom.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            bottom.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            bottom.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        ])
        self.view = root
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        if model.items.isEmpty { performLoad { try await self.model.start() } }
    }

    private func configureTable() {
        tableView.dataSource = self
        tableView.delegate = self
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = true
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.rowHeight = thumbnailSize + 12
        tableView.headerView = NSTableHeaderView()
        tableView.target = self
        tableView.doubleAction = #selector(openSelection)
        tableView.onSpace = { [weak self] in self?.togglePreview() }

        let columns: [(String, String, CGFloat, NSSortDescriptor)] = [
            ("name", "Ad", 450, NSSortDescriptor(key: "name", ascending: true, selector: #selector(NSString.localizedStandardCompare(_:)))),
            ("modificationDate", "Değişiklik Tarihi", 170, NSSortDescriptor(key: "modificationDate", ascending: false)),
            ("size", "Boyut", 110, NSSortDescriptor(key: "size", ascending: false)),
            ("kind", "Tür", 180, NSSortDescriptor(key: "kind", ascending: true))
        ]
        for (identifier, title, width, descriptor) in columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(identifier))
            column.title = title
            column.width = width
            column.minWidth = identifier == "name" ? 250 : 90
            column.sortDescriptorPrototype = descriptor
            tableView.addTableColumn(column)
        }
    }

    private func configureButton(_ button: NSButton, symbol: String, label: String, action: Selector) {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        button.bezelStyle = .texturedRounded
        button.target = self
        button.action = action
    }

    func numberOfRows(in tableView: NSTableView) -> Int { model.items.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row >= 0, row < model.items.count, let tableColumn else { return nil }
        let item = model.items[row]
        switch tableColumn.identifier.rawValue {
        case "name":
            let cell = (tableView.makeView(withIdentifier: .init("NameCell"), owner: self) as? NameCellView) ?? NameCellView()
            cell.identifier = .init("NameCell")
            cell.nameLabel.stringValue = item.name
            cell.nameLabel.textColor = item.isSymbolicLink ? .secondaryLabelColor : .labelColor
            cell.setThumbnailSize(thumbnailSize)
            let scale = view.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
            cell.thumbnailView.image = ThumbnailService.shared.thumbnail(for: item, size: thumbnailSize, scale: scale) { [weak self, weak cell] image in
                guard let self, let cell, row < self.model.items.count, self.model.items[row].identifier == item.identifier else { return }
                cell.thumbnailView.image = image
            }
            return cell
        case "modificationDate":
            return textCell(DateFormatter.browser.string(from: item.modificationDate), alignment: .left)
        case "size":
            return textCell(item.isDirectory ? "—" : ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file), alignment: .right)
        case "kind":
            return textCell(item.typeDescription, alignment: .left)
        default:
            return nil
        }
    }

    private func textCell(_ value: String, alignment: NSTextAlignment) -> NSTableCellView {
        let cell = NSTableCellView()
        let label = NSTextField(labelWithString: value)
        label.lineBreakMode = .byTruncatingTail
        label.alignment = alignment
        label.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(label)
        cell.textField = label
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        return cell
    }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        guard let descriptor = tableView.sortDescriptors.first, let key = descriptor.key else { return }
        switch key {
        case "modificationDate": model.sortKey = .modificationDate
        case "size": model.sortKey = .size
        case "kind": model.sortKey = .kind
        default: model.sortKey = .name
        }
        model.ascending = descriptor.ascending
        model.sort()
        tableView.reloadData()
    }

    @objc func openSelection() {
        let row = tableView.clickedRow >= 0 ? tableView.clickedRow : tableView.selectedRow
        guard row >= 0, row < model.items.count else { return }
        let item = model.items[row]
        if item.isDirectory {
            performLoad { try await self.model.navigate(to: item.url) }
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    @objc func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = model.currentURL
        panel.beginSheetModal(for: view.window!) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.performLoad { try await self?.model.navigate(to: url) }
        }
    }

    @objc private func goBack() { performLoad { try await self.model.goBack() } }
    @objc private func goForward() { performLoad { try await self.model.goForward() } }
    @objc private func goUp() { performLoad { try await self.model.goUp() } }
    @objc private func goHome() { performLoad { try await self.model.navigate(to: FileManager.default.homeDirectoryForCurrentUser) } }
    @objc private func changeThumbnailSize(_ sender: NSSlider) { thumbnailSize = CGFloat(sender.doubleValue) }

    private func performLoad(_ operation: @escaping @MainActor () async throws -> Void?) {
        loadTask?.cancel()
        ThumbnailService.shared.cancelAll()
        statusLabel.stringValue = "Yükleniyor…"
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await operation()
                guard !Task.isCancelled else { return }
                self.refreshUI()
            } catch {
                self.statusLabel.stringValue = "Klasör açılamadı"
                self.presentError(error)
            }
        }
    }

    private func refreshUI() {
        pathLabel.stringValue = model.currentURL.path
        pathLabel.toolTip = model.currentURL.path
        statusLabel.stringValue = "\(model.items.count) öğe • \(Int(thumbnailSize)) px"
        backButton.isEnabled = model.canGoBack
        forwardButton.isEnabled = model.canGoForward
        upButton.isEnabled = model.currentURL.path != "/"
        tableView.reloadData()
    }

    private func togglePreview() {
        let row = tableView.selectedRow
        guard row >= 0, row < model.items.count else { return }
        let item = model.items[row]
        guard !item.isDirectory else { return }

        if let previewWindow {
            previewWindow.close()
            self.previewWindow = nil
            return
        }
        if FileItem.isVideo(item.url) {
            if QLPreviewPanel.sharedPreviewPanelExists(), QLPreviewPanel.shared().isVisible { QLPreviewPanel.shared().orderOut(nil) }
            let controller = VideoPreviewWindowController(url: item.url)
            controller.onClose = { [weak self] in self?.previewWindow = nil }
            previewWindow = controller
            controller.showWindow(nil)
        } else {
            nativePreviewURL = item.url
            guard let panel = QLPreviewPanel.shared() else { return }
            panel.currentPreviewItemIndex = 0
            panel.reloadData()
            panel.isVisible ? panel.orderOut(nil) : panel.makeKeyAndOrderFront(nil)
        }
    }

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }
    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = self
        panel.delegate = self
    }
    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = nil
        panel.delegate = nil
    }
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { nativePreviewURL == nil ? 0 : 1 }
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! { nativePreviewURL as NSURL? }
}

private extension DateFormatter {
    static let browser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()
}

