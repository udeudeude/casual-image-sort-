import AppKit
import Foundation

final class FolderDropView: NSView {
    var onFolderDrop: ((URL) -> Void)?
    override init(frame: NSRect) { super.init(frame: frame); registerForDraggedTypes([.fileURL]) }
    required init?(coder: NSCoder) { fatalError("Not implemented") }
    private func folder(_ sender: NSDraggingInfo) -> URL? {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], urls.count == 1 else { return nil }
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: urls[0].path, isDirectory: &directory) && directory.boolValue ? urls[0] : nil
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { folder(sender) == nil ? [] : .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = folder(sender) else { return false }; onFolderDrop?(url); return true
    }
}

final class AspectFillImageView: NSView {
    var image: NSImage? { didSet { needsDisplay = true } }
    // Purely visual: the image file is never altered. Starred images stay clear.
    var showsUnstarredVignette = false {
        didSet { if oldValue != showsUnstarredVignette { needsDisplay = true } }
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill(); bounds.fill()
        guard let image = image, image.size.width > 0, image.size.height > 0, bounds.width > 0, bounds.height > 0 else { return }
        let scale = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let source = NSRect(x: (image.size.width - bounds.width / scale) / 2,
                            y: (image.size.height - bounds.height / scale) / 2,
                            width: bounds.width / scale, height: bounds.height / scale)
        image.draw(in: bounds, from: source, operation: .copy, fraction: 1, respectFlipped: true,
                   hints: [.interpolation: NSImageInterpolation.high])
        if showsUnstarredVignette { drawCornerVignettes() }
    }

    private func drawCornerVignettes() {
        guard let context = NSGraphicsContext.current?.cgContext, bounds.width > 0, bounds.height > 0 else { return }
        let colors = [NSColor.black.withAlphaComponent(0.64).cgColor,
                      NSColor.black.withAlphaComponent(0).cgColor] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: colors, locations: [0, 1]) else { return }
        // Elliptical gradients produce dark corners without blackening the whole frame.
        let radiusX = bounds.width * 0.47
        let radiusY = bounds.height * 0.30
        for corner in [CGPoint(x: bounds.minX, y: bounds.minY),
                       CGPoint(x: bounds.maxX, y: bounds.minY),
                       CGPoint(x: bounds.minX, y: bounds.maxY),
                       CGPoint(x: bounds.maxX, y: bounds.maxY)] {
            context.saveGState()
            context.translateBy(x: corner.x, y: corner.y)
            context.scaleBy(x: radiusX, y: radiusY)
            context.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0,
                                       endCenter: .zero, endRadius: 1, options: [])
            context.restoreGState()
        }
    }
}

final class TileView: NSView {
    let imageView = AspectFillImageView()
    let dudButton = NSButton(frame: .zero)
    var onImageClick: (() -> Void)?
    var onDudClick: (() -> Void)?
    var onCenterBack: (() -> Void)?
    var onCenterForward: (() -> Void)?
    var onCenterSpeedChange: ((TimeInterval) -> Void)?
    private let centerSpeedLabel = NSTextField(labelWithString: "40s")
    override init(frame: NSRect) {
        super.init(frame: frame)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        dudButton.title = ""
        // An outlined, transparent rejection target. Keep the image visible inside it.
        dudButton.isBordered = false
        dudButton.wantsLayer = true
        dudButton.layer?.backgroundColor = NSColor.clear.cgColor
        dudButton.layer?.cornerRadius = 14
        dudButton.layer?.borderColor = NSColor.white.cgColor
        dudButton.layer?.borderWidth = 2
        // The shadow keeps the white outline legible over very pale photographs.
        dudButton.layer?.shadowColor = NSColor.black.cgColor
        dudButton.layer?.shadowOpacity = 0.9
        dudButton.layer?.shadowRadius = 2
        dudButton.layer?.shadowOffset = .zero
        dudButton.toolTip = "Mark this image as a dud and skip it"
        dudButton.translatesAutoresizingMaskIntoConstraints = false
        dudButton.target = self
        dudButton.action = #selector(markDud)
        addSubview(dudButton)
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
            dudButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            dudButton.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            dudButton.widthAnchor.constraint(equalToConstant: 28),
            dudButton.heightAnchor.constraint(equalToConstant: 28)
        ])
    }
    required init?(coder: NSCoder) { fatalError("Not implemented") }

    /// Only the middle tile receives playback controls. All buttons are inside
    /// its bounds and therefore remain visible in native full-screen mode.
    func installCenterControls() {
        let back = NSButton(title: "‹", target: self, action: #selector(centerBack))
        let forward = NSButton(title: "›", target: self, action: #selector(centerForward))
        let speed = NSSlider(frame: .zero)
        speed.minValue = 0
        speed.maxValue = 1
        speed.doubleValue = log(40.0 / 120.0) / log(5.0 / 120.0)
        speed.target = self
        speed.action = #selector(centerSpeedChanged(_:))
        speed.isContinuous = true
        speed.toolTip = "Slide right for faster changes (5–120 seconds per star)"
        for button in [back, forward] {
            button.isBordered = false
            button.font = NSFont.systemFont(ofSize: 22, weight: .medium)
            button.contentTintColor = NSColor.white
        }
        back.toolTip = "Previous center image"
        forward.toolTip = "Next center image"
        centerSpeedLabel.textColor = .white
        centerSpeedLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        centerSpeedLabel.alignment = .right
        let controls = NSStackView(views: [back, speed, centerSpeedLabel, forward])
        controls.orientation = .horizontal
        controls.alignment = .centerY
        controls.spacing = 7
        controls.edgeInsets = NSEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
        controls.wantsLayer = true
        controls.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.40).cgColor
        controls.layer?.cornerRadius = 9
        controls.translatesAutoresizingMaskIntoConstraints = false
        addSubview(controls)
        NSLayoutConstraint.activate([
            controls.centerXAnchor.constraint(equalTo: centerXAnchor),
            controls.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            controls.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -20),
            speed.widthAnchor.constraint(equalToConstant: 115),
            centerSpeedLabel.widthAnchor.constraint(equalToConstant: 34),
            back.widthAnchor.constraint(equalToConstant: 24),
            forward.widthAnchor.constraint(equalToConstant: 24)
        ])
    }

    @objc private func centerBack() { onCenterBack?() }
    @objc private func centerForward() { onCenterForward?() }
    @objc private func centerSpeedChanged(_ slider: NSSlider) {
        let seconds = TimeInterval(Int((120.0 * pow(5.0 / 120.0, slider.doubleValue)).rounded()))
        centerSpeedLabel.stringValue = "\(Int(seconds))s"
        onCenterSpeedChange?(seconds)
    }
    @objc private func markDud() { onDudClick?() }
    override func mouseDown(with event: NSEvent) { onImageClick?() }
}

struct Ratings: Codable {
    var stars: Set<String> = []
    var duds: Set<String> = []
}

final class TileState {
    var history: [URL] = []
    var index = -1
    var phase: Phase = .random
    var selectedStar: String? // provisional star: replaced if another rewind click follows
    enum Phase { case random, hold, forward, star }
}

final class WallController: NSViewController {
    private let centerIndex = 4
    private let status = NSTextField(labelWithString: "Drop an image folder here, or choose a folder")
    private let chooseButton = NSButton(title: "Choose Folder", target: nil, action: nil)
    private let pauseButton = NSButton(title: "Pause", target: nil, action: nil)
    private let fullscreenButton = NSButton(title: "Full Screen", target: nil, action: nil)
    private let moveRejectsButton = NSButton(title: "Move Rejects", target: nil, action: nil)
    private var centerSpeed: TimeInterval = 40
    private var controlBar: NSStackView?
    private var wallTopConstraint: NSLayoutConstraint?
    private var escapeMonitor: Any?
    private var tiles: [TileView] = []
    private var states: [TileState] = []
    private var deadlines: [Date?] = []
    private var deck: [URL] = []
    private var remaining: [URL] = []
    private var ratings = Ratings()
    private var folder: URL?
    private var paused = false
    private var pauseStarted = Date()
    private var timer: Timer?
    private var securityScoped = false
    private let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "gif", "tif", "tiff", "bmp", "heic", "heif", "webp"]

    override func loadView() {
        let root = FolderDropView(frame: .zero)
        root.onFolderDrop = { [weak self] url in self?.loadFolder(url) }
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.black.cgColor
        view = root
        let bar = NSStackView()
        bar.orientation = .horizontal; bar.spacing = 12; bar.alignment = .centerY
        bar.translatesAutoresizingMaskIntoConstraints = false
        chooseButton.target = self; chooseButton.action = #selector(chooseFolder)
        pauseButton.target = self; pauseButton.action = #selector(togglePause)
        fullscreenButton.target = self; fullscreenButton.action = #selector(toggleFullScreen)
        pauseButton.isEnabled = false
        moveRejectsButton.target = self
        moveRejectsButton.action = #selector(moveRejects)
        moveRejectsButton.toolTip = "Move all rejected images into the rejects subfolder"
        moveRejectsButton.isEnabled = false
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingMiddle
        for item in [chooseButton, pauseButton, fullscreenButton, moveRejectsButton, status] { bar.addArrangedSubview(item) }
        root.addSubview(bar)
        controlBar = bar
        NotificationCenter.default.addObserver(self, selector: #selector(fullScreenDidChange), name: NSWindow.didEnterFullScreenNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(fullScreenDidChange), name: NSWindow.didExitFullScreenNotification, object: nil)
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, event.keyCode == 53, let window = self.view.window,
                  window.isKeyWindow, window.styleMask.contains(.fullScreen) else { return event }
            window.toggleFullScreen(nil)
            return nil
        }

        let wall = NSStackView()
        wall.orientation = .horizontal; wall.distribution = .fillEqually; wall.spacing = 3
        wall.translatesAutoresizingMaskIntoConstraints = false
        // Indices 0...3 left, 4 center, 5...8 right.
        for group in 0..<3 {
            if group == 1 {
                wall.addArrangedSubview(makeTile())
            } else {
                let side = NSStackView()
                side.orientation = .vertical; side.distribution = .fillEqually; side.spacing = 3
                for _ in 0..<2 {
                    let row = NSStackView()
                    row.orientation = .horizontal; row.distribution = .fillEqually; row.spacing = 3
                    for _ in 0..<2 { row.addArrangedSubview(makeTile()) }
                    side.addArrangedSubview(row)
                }
                wall.addArrangedSubview(side)
            }
        }
        root.addSubview(wall)
        let topConstraint = wall.topAnchor.constraint(equalTo: bar.bottomAnchor, constant: 10)
        wallTopConstraint = topConstraint
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            bar.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            bar.topAnchor.constraint(equalTo: root.topAnchor, constant: 10),
            bar.heightAnchor.constraint(equalToConstant: 30),
            topConstraint,
            wall.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 3),
            wall.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -3),
            wall.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -3)
        ])
        timer = Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer?.tolerance = 0.025
    }

    private func makeTile() -> TileView {
        let tile = TileView(frame: .zero)
        let i = tiles.count
        // The center slot is a viewer, not a place to nominate a star.
        if i == centerIndex {
            tile.installCenterControls()
            tile.onCenterBack = { [weak self] in self?.browseCenter(backward: true) }
            tile.onCenterForward = { [weak self] in self?.browseCenter(backward: false) }
            tile.onCenterSpeedChange = { [weak self] seconds in self?.changeCenterSpeed(seconds) }
        } else {
            tile.onImageClick = { [weak self] in self?.selectImage(at: i) }
        }
        tile.onDudClick = { [weak self] in self?.markDud(at: i) }
        tiles.append(tile); states.append(TileState()); deadlines.append(nil)
        return tile
    }

    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false; panel.prompt = "Use Folder"
        if panel.runModal() == .OK, let url = panel.url { loadFolder(url) }
    }

    private func ratingFile() -> URL? { folder?.appendingPathComponent("RandomImageWall-ratings.json") }
    private func saveRatings() {
        guard let file = ratingFile() else { return }
        do {
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(ratings).write(to: file, options: .atomic)
        } catch { status.stringValue = "Could not save ratings: \(error.localizedDescription)" }
    }
    private func loadRatings() {
        guard let file = ratingFile(), let data = try? Data(contentsOf: file),
              let saved = try? JSONDecoder().decode(Ratings.self, from: data) else { ratings = Ratings(); return }
        ratings = saved
        ratings.stars.subtract(ratings.duds)
    }
    private func key(_ url: URL) -> String { url.lastPathComponent }
    private func allowed(_ url: URL) -> Bool { !ratings.duds.contains(key(url)) }
    private func stars() -> [URL] { deck.filter { ratings.stars.contains(key($0)) && allowed($0) } }

    private func loadFolder(_ url: URL) {
        if securityScoped, let old = folder { old.stopAccessingSecurityScopedResource() }
        securityScoped = url.startAccessingSecurityScopedResource()
        folder = url
        loadRatings()
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])) ?? []
        deck = files.filter { imageExtensions.contains($0.pathExtension.lowercased()) && ((try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true) }.shuffled()
        remaining = deck.filter { allowed($0) }.shuffled()
        paused = false; pauseButton.title = "Pause"; pauseButton.isEnabled = !remaining.isEmpty
        for i in tiles.indices { states[i] = TileState(); deadlines[i] = nil; tiles[i].imageView.image = nil }
        guard !remaining.isEmpty else { status.stringValue = "No eligible images in folder"; return }
        for i in tiles.indices { showNext(i) }
        if !stars().isEmpty && states[centerIndex].phase != .star { showStar(centerIndex) }
        updateStatus()
        if view.window?.styleMask.contains(.fullScreen) == false { view.window?.toggleFullScreen(nil) }
    }

    private func updateStatus() {
        status.stringValue = "\(deck.count) images · \(ratings.stars.count) stars · \(ratings.duds.count) duds"
        moveRejectsButton.isEnabled = folder != nil && deck.contains { ratings.duds.contains(key($0)) }
    }

    @objc private func moveRejects() {
        guard let folder = folder else { return }
        let result = RejectFileMover.move(knownDuds: ratings.duds, in: folder, imageExtensions: imageExtensions)
        let moved = Set(result.movedSourceURLs.map { $0.standardizedFileURL })
        if !moved.isEmpty {
            deck.removeAll { moved.contains($0.standardizedFileURL) }
            remaining.removeAll { moved.contains($0.standardizedFileURL) }
        }
        updateStatus()
        status.stringValue = "Moved \(result.movedSourceURLs.count) rejects into rejects/"
        if !result.errors.isEmpty {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Some rejects could not be moved"
            alert.informativeText = result.errors.prefix(8).joined(separator: "\n")
            if result.errors.count > 8 {
                alert.informativeText += "\n… and \(result.errors.count - 8) more."
            }
            alert.runModal()
        }
    }

    private func changeCenterSpeed(_ seconds: TimeInterval) {
        centerSpeed = seconds
        if states[centerIndex].phase == .star {
            deadlines[centerIndex] = (paused ? pauseStarted : Date()).addingTimeInterval(centerSpeed)
        }
    }

    private func browseCenter(backward: Bool) {
        guard !paused, states[centerIndex].index >= 0 else { return }
        let center = states[centerIndex]
        let starMode = !stars().isEmpty
        // In star mode, history may contain pre-star images; never display those.
        func eligible(_ url: URL) -> Bool {
            allowed(url) && (!starMode || ratings.stars.contains(key(url)))
        }
        if backward {
            guard center.index > 0 else { return }
            var previous = center.index - 1
            while previous >= 0 && !eligible(center.history[previous]) { previous -= 1 }
            guard previous >= 0 else { return }
            center.index = previous
        } else {
            var next = center.index + 1
            while next < center.history.count && !eligible(center.history[next]) { next += 1 }
            if next < center.history.count {
                center.index = next
            } else {
                if starMode { showStar(centerIndex) } else { showNext(centerIndex) }
                return
            }
        }
        center.phase = starMode ? .star : .random
        center.selectedStar = nil
        display(center.history[center.index], at: centerIndex)
        deadlines[centerIndex] = Date().addingTimeInterval(starMode ? centerSpeed : Double.random(in: 5...10))
    }
    private func draw() -> URL? {
        if remaining.isEmpty { remaining = deck.filter { allowed($0) }.shuffled() }
        return remaining.popLast()
    }
    private func display(_ url: URL, at i: Int) {
        tiles[i].imageView.image = NSImage(contentsOf: url)
        tiles[i].imageView.showsUnstarredVignette = !ratings.stars.contains(key(url))
    }

    // Star status is global: if a picture appears in two slots, both must update.
    private func refreshVignettes() {
        for i in tiles.indices {
            let state = states[i]
            guard state.index >= 0, state.index < state.history.count else { continue }
            tiles[i].imageView.showsUnstarredVignette = !ratings.stars.contains(key(state.history[state.index]))
        }
    }
    private func showNext(_ i: Int) {
        if i == centerIndex && !stars().isEmpty { showStar(i); return }
        guard let url = draw() else { tiles[i].imageView.image = nil; deadlines[i] = nil; return }
        let state = states[i]
        state.history.append(url); state.index = state.history.count - 1
        state.phase = .random; state.selectedStar = nil
        display(url, at: i)
        deadlines[i] = Date().addingTimeInterval(Double.random(in: 5...10))
    }
    private func showStar(_ i: Int) {
        let choices = stars()
        guard !choices.isEmpty else { showNext(i); return }
        let current = states[i].index >= 0 ? states[i].history[states[i].index] : nil
        let alternatives = choices.filter { $0 != current }
        let url = (alternatives.isEmpty ? choices : alternatives).randomElement()!
        states[i].history.append(url)
        states[i].index = states[i].history.count - 1
        states[i].phase = .star; states[i].selectedStar = nil
        display(url, at: i)
        deadlines[i] = Date().addingTimeInterval(centerSpeed)
    }

    private func selectImage(at i: Int) {
        guard !paused, states[i].index >= 0 else { return }
        // The center slot never accepts or nominates stars, even before star mode.
        if i == centerIndex { return }
        let state = states[i]
        // First click holds the CURRENT image. Further clicks rewind one step each.
        if state.phase == .hold, state.index > 0 {
            if let previous = state.selectedStar { ratings.stars.remove(previous) }
            state.index -= 1
            // Skip images already marked as duds.
            while state.index > 0 && !allowed(state.history[state.index]) { state.index -= 1 }
            display(state.history[state.index], at: i)
        }
        let url = state.history[state.index]
        if allowed(url) {
            ratings.stars.insert(key(url)); ratings.duds.remove(key(url))
            state.selectedStar = key(url)
            saveRatings()
        }
        state.phase = .hold
        refreshVignettes()
        deadlines[i] = Date().addingTimeInterval(40)
        if !stars().isEmpty && states[centerIndex].phase != .star { showStar(centerIndex) }
        updateStatus()
    }

    private func markDud(at i: Int) {
        guard !paused, states[i].index >= 0 else { return }
        let url = states[i].history[states[i].index]
        ratings.duds.insert(key(url)); ratings.stars.remove(key(url))
        // Any provisional star selection of this image is invalidated everywhere.
        for state in states where state.selectedStar == key(url) { state.selectedStar = nil }
        remaining.removeAll { key($0) == key(url) }
        saveRatings()
        // Remove the dud immediately from every visible slot, not only the clicked one.
        for slot in tiles.indices where states[slot].index >= 0 && key(states[slot].history[states[slot].index]) == key(url) {
            showNext(slot)
        }
        if stars().isEmpty && states[centerIndex].phase == .star { showNext(centerIndex) }
        refreshVignettes()
        updateStatus()
    }

    @objc private func tick() {
        guard !paused else { return }
        let now = Date()
        for i in tiles.indices {
            guard let due = deadlines[i], now >= due else { continue }
            let state = states[i]
            if state.phase == .star { showStar(i); continue }
            if state.phase == .hold || state.phase == .forward {
                state.selectedStar = nil
                var next = state.index + 1
                while next < state.history.count && !allowed(state.history[next]) { next += 1 }
                if next < state.history.count {
                    state.index = next; state.phase = .forward
                    display(state.history[next], at: i)
                    deadlines[i] = now.addingTimeInterval(2)
                } else { showNext(i) }
            } else { showNext(i) }
        }
    }

    @objc private func togglePause() {
        guard !deck.isEmpty else { return }
        if paused {
            let elapsed = Date().timeIntervalSince(pauseStarted)
            deadlines = deadlines.map { $0?.addingTimeInterval(elapsed) }
            paused = false; pauseButton.title = "Pause"
        } else { pauseStarted = Date(); paused = true; pauseButton.title = "Resume" }
    }
    @objc private func fullScreenDidChange() {
        let fullScreen = view.window?.styleMask.contains(.fullScreen) ?? false
        controlBar?.isHidden = fullScreen
        wallTopConstraint?.isActive = false
        if let wall = view.subviews.last {
            let constraint = wall.topAnchor.constraint(equalTo: fullScreen ? view.topAnchor : controlBar!.bottomAnchor, constant: fullScreen ? 3 : 10)
            constraint.isActive = true
            wallTopConstraint = constraint
        }
    }
    @objc private func toggleFullScreen() { view.window?.toggleFullScreen(nil) }
    deinit {
        timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        if let monitor = escapeMonitor { NSEvent.removeMonitor(monitor) }
        if securityScoped, let folder = folder { folder.stopAccessingSecurityScopedResource() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = WallController()
        window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 1440, height: 900),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Random Image Wall"
        window.contentViewController = controller
        window.minSize = NSSize(width: 600, height: 380)
        window.center(); window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
let menu = NSMenu(); let appItem = NSMenuItem(); menu.addItem(appItem)
let appMenu = NSMenu()
appMenu.addItem(withTitle: "Quit Random Image Wall", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appItem.submenu = appMenu; app.mainMenu = menu
app.run()