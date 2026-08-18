import AppKit
import VLCBridge

public final class VideoPlayerViewController: NSViewController {
    private let videoView = NSView()
    private let playButton = NSButton()
    private let timeline = NSSlider()
    private let timeLabel = NSTextField(labelWithString: "00:00 / 00:00")
    private let volumeSlider = NSSlider(value: 100, minValue: 0, maxValue: 100, target: nil, action: nil)
    private let errorLabel = NSTextField(wrappingLabelWithString: "")
    private var player: BLVLCPlayer?
    private var timer: Timer?
    private var isSeeking = false
    private var currentURL: URL?

    public override func loadView() {
        let root = NSView()
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.black.cgColor

        videoView.wantsLayer = true
        videoView.layer?.backgroundColor = NSColor.black.cgColor
        videoView.translatesAutoresizingMaskIntoConstraints = false

        playButton.image = NSImage(systemSymbolName: "pause.fill", accessibilityDescription: "Oynat veya duraklat")
        playButton.bezelStyle = .texturedRounded
        playButton.target = self
        playButton.action = #selector(togglePlayback)

        timeline.isContinuous = true
        timeline.target = self
        timeline.action = #selector(seek)
        timeline.setAccessibilityLabel("Video konumu")

        timeLabel.textColor = .white
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        timeLabel.alignment = .center

        let volumeIcon = NSImageView(image: NSImage(systemSymbolName: "speaker.wave.2.fill", accessibilityDescription: "Ses") ?? NSImage())
        volumeIcon.contentTintColor = .white
        volumeSlider.frame.size.width = 90
        volumeSlider.target = self
        volumeSlider.action = #selector(changeVolume)
        volumeSlider.setAccessibilityLabel("Ses düzeyi")

        let fullScreenButton = NSButton(image: NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: "Tam ekran") ?? NSImage(), target: self, action: #selector(toggleFullScreen))
        fullScreenButton.bezelStyle = .texturedRounded

        let controls = NSStackView(views: [playButton, timeline, timeLabel, volumeIcon, volumeSlider, fullScreenButton])
        controls.orientation = .horizontal
        controls.alignment = .centerY
        controls.spacing = 10
        controls.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        controls.translatesAutoresizingMaskIntoConstraints = false
        controls.wantsLayer = true
        controls.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.72).cgColor

        timeline.setContentHuggingPriority(.defaultLow, for: .horizontal)
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        volumeSlider.setContentHuggingPriority(.required, for: .horizontal)

        errorLabel.textColor = .white
        errorLabel.alignment = .center
        errorLabel.font = .systemFont(ofSize: 15, weight: .medium)
        errorLabel.isHidden = true
        errorLabel.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(videoView)
        root.addSubview(controls)
        root.addSubview(errorLabel)
        NSLayoutConstraint.activate([
            videoView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            videoView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            videoView.topAnchor.constraint(equalTo: root.topAnchor),
            videoView.bottomAnchor.constraint(equalTo: controls.topAnchor),
            controls.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            controls.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            controls.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            timeline.widthAnchor.constraint(greaterThanOrEqualToConstant: 180),
            errorLabel.centerXAnchor.constraint(equalTo: videoView.centerXAnchor),
            errorLabel.centerYAnchor.constraint(equalTo: videoView.centerYAnchor),
            errorLabel.widthAnchor.constraint(lessThanOrEqualTo: root.widthAnchor, multiplier: 0.8)
        ])
        self.view = root
    }

    public func load(url: URL, autoplay: Bool = true) throws {
        loadViewIfNeeded()
        stop()
        currentURL = url
        errorLabel.isHidden = true
        let newPlayer = BLVLCPlayer(videoView: videoView)
        try newPlayer.open(url)
        player = newPlayer
        newPlayer.volume = Int32(UserDefaults.standard.integer(forKey: "VideoVolume").clamped(to: 0...100, defaultValue: 100))
        volumeSlider.integerValue = Int(newPlayer.volume)
        if autoplay { newPlayer.play() }
        updatePlayButton()
        timer = Timer.scheduledTimer(timeInterval: 0.25, target: self, selector: #selector(updateUI), userInfo: nil, repeats: true)
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        player?.stop()
        player = nil
        timeline.doubleValue = 0
        timeLabel.stringValue = "00:00 / 00:00"
    }

    public func show(error message: String) {
        loadViewIfNeeded()
        errorLabel.stringValue = message
        errorLabel.isHidden = false
    }

    @objc private func togglePlayback() {
        guard let player else { return }
        player.isPlaying ? player.pause() : player.play()
        updatePlayButton()
    }

    @objc private func seek() {
        player?.position = Float(timeline.doubleValue)
    }

    @objc private func changeVolume() {
        player?.volume = Int32(volumeSlider.integerValue)
        UserDefaults.standard.set(volumeSlider.integerValue, forKey: "VideoVolume")
    }

    @objc private func toggleFullScreen() {
        view.window?.toggleFullScreen(nil)
    }

    @objc private func updateUI() {
        guard let player else { return }
        timeline.doubleValue = Double(max(0, player.position))
        timeLabel.stringValue = "\(format(player.currentTime)) / \(format(player.duration))"
        updatePlayButton()
    }

    private func updatePlayButton() {
        let symbol = player?.isPlaying == true ? "pause.fill" : "play.fill"
        playButton.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Oynat veya duraklat")
    }

    private func format(_ milliseconds: Int64) -> String {
        let totalSeconds = max(0, milliseconds / 1_000)
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60
        return hours > 0 ? String(format: "%02lld:%02lld:%02lld", hours, minutes, seconds) : String(format: "%02lld:%02lld", minutes, seconds)
    }

    deinit { stop() }
}

private extension Int {
    func clamped(to range: ClosedRange<Int>, defaultValue: Int) -> Int {
        self == 0 && UserDefaults.standard.object(forKey: "VideoVolume") == nil ? defaultValue : Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
