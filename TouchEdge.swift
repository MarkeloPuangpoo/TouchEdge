import AppKit
import ApplicationServices
import IOKit.hidsystem
import Observation
import UniformTypeIdentifiers

enum Mode: String, CaseIterable {
    case off = "ปิด"
    case preview = "ทดลอง"
    case active = "ใช้งาน"
}

@MainActor
@Observable
final class TouchEdgeModel {
    var mode: Mode = .preview {
        didSet {
            guard mode != oldValue else { return }
            recognizer = GestureRecognizer()
            lastGesture = nil
            status = mode == .off ? "พักการตรวจจับ" : "รอท่าทาง"
        }
    }
    private(set) var status = "รอท่าทาง"
    private(set) var lastGesture: Gesture?
    private(set) var connected: Bool
    private(set) var accessibility: Bool
    private(set) var target: URL
    let appLibrary = [
        "/System/Applications/Apps.app", "/System/Applications/Launchpad.app"
    ].first { FileManager.default.fileExists(atPath: $0) }
    private var recognizer = GestureRecognizer()
    private var trackpad: Trackpad?
    private let defaults: UserDefaults
    private let checkAccessibility: () -> Bool

    convenience init() {
        self.init(defaults: .standard, connected: false, checkAccessibility: CGPreflightPostEventAccess)
        trackpad = Trackpad { [weak self] in self?.receive($0, count: $1, time: $2) }
        connected = trackpad != nil
    }

    init(defaults: UserDefaults, connected: Bool, checkAccessibility: @escaping () -> Bool) {
        self.defaults = defaults
        self.connected = connected
        self.checkAccessibility = checkAccessibility
        accessibility = checkAccessibility()
        target = defaults.url(forKey: "appTarget") ?? URL(fileURLWithPath: "/System/Applications/Calculator.app")
    }

    func selectApp() {
        let panel = NSOpenPanel()
        panel.title = "เลือกแอปสำหรับมุมบนขวา"
        panel.prompt = "เลือก"
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.applicationBundle]
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            self?.finishAppSelection(response, url: panel.url)
        }
    }

    func finishAppSelection(_ response: NSApplication.ModalResponse, url: URL?) {
        guard response == .OK, let url else { return }
        target = url
        defaults.set(url, forKey: "appTarget")
    }

    func refreshPermission() {
        accessibility = checkAccessibility()
    }

    func requestPermission() {
        _ = CGRequestPostEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    var targetName: String { target.deletingPathExtension().lastPathComponent }
    var libraryName: String {
        appLibrary.map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent } ?? "Applications"
    }

    var needsAccessibility: Bool { connected && mode == .active && !accessibility }

    var panelStatus: String {
        if !connected { return "เชื่อมต่อแทร็กแพดไม่ได้" }
        if needsAccessibility && lastGesture == nil { return "ต้องเปิดสิทธิ์สำหรับคำสั่งระบบ" }
        return status
    }

    func receive(_ sample: TouchSample?, count: Int, time: Double) {
        guard connected, mode != .off,
              let gesture = recognizer.process(sample, count: count, time: time) else { return }
        lastGesture = gesture
        switch gesture {
        case let .step(edge, up):
            status = (up ? "เพิ่ม" : "ลด") + (edge == .brightness ? "ความสว่าง" : "เสียง")
        case let .doubleTap(corner):
            switch corner {
            case .topLeft: status = "เลือกพื้นที่แคป"
            case .topRight: status = "เปิด " + targetName
            case .bottomLeft: status = "เปิด " + libraryName
            case .bottomRight: status = "ล็อกหน้าจอ"
            }
        }
        if mode == .active { perform(gesture) }
    }

    private func perform(_ gesture: Gesture) {
        switch gesture {
        case .doubleTap(.topRight):
            if !NSWorkspace.shared.open(target) { status = "เปิดแอปที่เลือกไม่ได้" }
            return
        case .doubleTap(.bottomLeft):
            if let appLibrary {
                if !NSWorkspace.shared.open(URL(fileURLWithPath: appLibrary)) { status = "เปิดรายการแอปไม่ได้" }
            } else {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
            }
            return
        default: break
        }

        refreshPermission()
        guard accessibility else { return }

        switch gesture {
        case let .step(.brightness, up):
            postMediaKey(up ? NX_KEYTYPE_BRIGHTNESS_UP : NX_KEYTYPE_BRIGHTNESS_DOWN)
        case let .step(.volume, up):
            postMediaKey(up ? NX_KEYTYPE_SOUND_UP : NX_KEYTYPE_SOUND_DOWN)
        case .doubleTap(.topLeft):
            postShortcut(21, modifiers: [.maskCommand, .maskShift])
        case .doubleTap(.bottomRight):
            postShortcut(12, modifiers: [.maskCommand, .maskControl])
        default: break
        }
    }

    private func postShortcut(_ key: CGKeyCode, modifiers: CGEventFlags) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            event?.flags = modifiers
            event?.post(tap: .cghidEventTap)
        }
    }

    private func postMediaKey(_ key: Int32) {
        for state in [0x0A, 0x0B] {
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                data1: (Int(key) << 16) | (state << 8), data2: -1
            )
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
