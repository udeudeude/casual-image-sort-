import AppKit
import Foundation

struct Ratings: Decodable {
    let stars: Set<String>
    let duds: Set<String>
}

final class FolderDropView: NSView {
    var onFolder: ((URL) -> Void)?
    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    private func folderURL(_ sender: NSDraggingInfo) -> URL? {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], urls.count == 1 else { return nil }
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: urls[0].path, isDirectory: &directory) && directory.boolValue ? urls[0] : nil
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { folderURL(sender) == nil ? [] : .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = folderURL(sender) else { return false }
        onFolder?(url)
        return true
    }
}

final class FillImageView: NSView {
    var image: NSImage? { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        guard let image = image, image.size.width > 0, image.size.height > 0, bounds.width > 0, bounds.height > 0 else { return }
        let scale = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let source = NSRect(x: (image.size.width - bounds.width / scale) / 2,
                            y: (image.size.height - bounds.height / scale) / 2,
                            width: bounds.width / scale, height: bounds.height / scale)
        image.draw(in: bounds, from: source, operation: .copy, fraction: 1, respectFlipped: true,
                   hints: [.interpolation: NSImageInterpolation.high])
    }
}

final class StarsController: NSViewController {
    private let choose = NSButton(title: "Choose Folder", target: nil, action: nil)
    private let fullscreen = NSButton(title: "Full Screen", target: nil, action: nil)
    private let message = NSTextField(labelWithString: "Drop a rated image folder here, or choose a folder")
    private let images = (0..<3).map { _ in FillImageView() }
    private var controlBar: NSStackView?
    private var wallTop: NSLayoutConstraint?
    private var stars: [URL] = []
    private var bag: [URL] = []
    private var current: [URL?] = Array(repeating: nil, count: 3)
    private var deadlines: [Date?] = Array(repeating: nil, count: 3)
    private var timer: Timer?
    private var folder: URL?
    private var securityScoped = false
    private var escapeMonitor: Any?
    private let extensions: Set<String> = ["jpg", "jpeg", "png", "gif", "tif", "tiff", "bmp", "heic", "heif", "webp"]

    override func loadView() {
        let root = FolderDropView(frame: NSRect(x: 0, y: 0, width: 1200, height: 700))
        root.onFolder = { [weak self] url in self?.loadFolder(url) }
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.black.cgColor
        view = root

        choose.target = self; choose.action = #selector(chooseFolder)
        fullscreen.target = self; fullscreen.action = #selector(toggleFullScreen)
        message.textColor = .white
        message.lineBreakMode = .byTruncatingTail
        let bar = NSStackView(views: [choose, fullscreen, message])
        bar.orientation = .horizontal; bar.spacing = 12; bar.alignment = .centerY
        bar.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(bar)
        controlBar = bar

        let wall = NSStackView(views: images)
        wall.orientation = .horizontal; wall.spacing = 2; wall.distribution = .fillEqually
        wall.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(wall)
        for image in images { image.translatesAutoresizingMaskIntoConstraints = false }
        let top = wall.topAnchor.constraint(equalTo: bar.bottomAnchor, constant: 10)
        wallTop = top
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            bar.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            bar.topAnchor.constraint(equalTo: root.topAnchor, constant: 10),
            bar.heightAnchor.constraint(equalToConstant: 32),
            wall.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            wall.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            wall.bottomAnchor.constraint(equalTo: root.bottomAnchor), top
        ])
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.tick() }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        updateFullscreenUI()
        NotificationCenter.default.addObserver(self, selector: #selector(fullscreenChanged), name: NSWindow.didEnterFullScreenNotification, object: view.window)
        NotificationCenter.default.addObserver(self, selector: #selector(fullscreenChanged), name: NSWindow.didExitFullScreenNotification, object: view.window)
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, self?.view.window?.styleMask.contains(.fullScreen) == true {
                self?.view.window?.toggleFullScreen(nil)
                return nil
            }
            return event
        }
    }
    deinit {
        timer?.invalidate()
        if let monitor = escapeMonitor { NSEvent.removeMonitor(monitor) }
        NotificationCenter.default.removeObserver(self)
        if securityScoped { folder?.stopAccessingSecurityScopedResource() }
    }
    @objc private func fullscreenChanged() { updateFullscreenUI() }
    private func updateFullscreenUI() {
        let full = view.window?.styleMask.contains(.fullScreen) == true
        controlBar?.isHidden = full
        wallTop?.isActive = false
        wallTop = images[0].superview!.topAnchor.constraint(equalTo: full ? view.topAnchor : controlBar!.bottomAnchor, constant: full ? 0 : 10)
        wallTop?.isActive = true
    }
    @objc private func toggleFullScreen() { view.window?.toggleFullScreen(nil) }
    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false; panel.prompt = "Show Stars"
        if panel.runModal() == .OK, let url = panel.url { loadFolder(url) }
    }
    private func loadFolder(_ url: URL) {
        if securityScoped { folder?.stopAccessingSecurityScopedResource() }
        securityScoped = url.startAccessingSecurityScopedResource()
        folder = url
        stars = []; bag = []; current = Array(repeating: nil, count: 3)
        deadlines = Array(repeating: nil, count: 3)
        images.forEach { $0.image = nil }
        let ratingsURL = url.appendingPathComponent("RandomImageWall-ratings.json")
        guard let data = try? Data(contentsOf: ratingsURL),
              let ratings = try? JSONDecoder().decode(Ratings.self, from: data) else {
            message.stringValue = "No readable RandomImageWall-ratings.json found in this folder"
            return
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])) ?? []
        stars = files.filter {
            extensions.contains($0.pathExtension.lowercased()) && ratings.stars.contains($0.lastPathComponent) &&
            !ratings.duds.contains($0.lastPathComponent) &&
            ((try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true)
        }.shuffled()
        message.stringValue = stars.isEmpty ? "No eligible stars found in this folder" : "\(stars.count) stars"
        guard !stars.isEmpty else { return }
        for index in 0..<3 { nextImage(index) }
    }
    private func drawNextURL(for index: Int) -> URL? {
        guard !stars.isEmpty else { return nil }
        if bag.isEmpty { bag = stars.shuffled() }
        if stars.count > 1, let currentURL = current[index], bag.count > 1,
           let pos = bag.firstIndex(of: currentURL) { bag.swapAt(pos, bag.count - 1) }
        return bag.removeFirst()
    }
    private func nextImage(_ index: Int) {
        guard let url = drawNextURL(for: index) else { return }
        current[index] = url
        images[index].image = NSImage(contentsOf: url)
        deadlines[index] = Date().addingTimeInterval(Double.random(in: 5...30))
    }
    private func tick() {
        let now = Date()
        for index in 0..<3 {
            if let deadline = deadlines[index], now >= deadline { nextImage(index) }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 700),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Star Wall"
        window.center()
        window.contentViewController = StarsController()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()