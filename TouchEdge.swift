import AppKit
import ApplicationServices
import IOKit.hidsystem
import SwiftUI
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
            recognizer = GestureRecognizer()
            status = mode == .off ? "พักการตรวจจับ" : "รอท่าทาง"
        }
    }
    var status = "รอท่าทาง"
    var connected = false
    var accessibility = CGPreflightPostEventAccess()
    var target = UserDefaults.standard.url(forKey: "appTarget") ?? URL(fileURLWithPath: "/System/Applications/Calculator.app")
    let appLibrary = [
        "/System/Applications/Apps.app", "/System/Applications/Launchpad.app"
    ].first { FileManager.default.fileExists(atPath: $0) }
    private var recognizer = GestureRecognizer()
    private var trackpad: Trackpad?

    init() {
        trackpad = Trackpad { [weak self] in self?.receive($0, count: $1, time: $2) }
        connected = trackpad != nil
        if !connected { status = "เชื่อมต่อแทร็กแพดไม่ได้" }
    }

    func selectApp() {
        let panel = NSOpenPanel()
        panel.title = "เลือกแอปสำหรับมุมบนขวา"
        panel.prompt = "เลือก"
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.applicationBundle]
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.target = url
            UserDefaults.standard.set(url, forKey: "appTarget")
        }
    }

    func refreshPermission() {
        accessibility = CGPreflightPostEventAccess()
    }

    func requestPermission() {
        _ = CGRequestPostEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    var targetName: String { target.deletingPathExtension().lastPathComponent }
    var libraryName: String { appLibrary?.contains("Launchpad") == true ? "Launchpad" : "Apps" }

    private func receive(_ sample: TouchSample?, count: Int, time: Double) {
        guard mode != .off, let gesture = recognizer.process(sample, count: count, time: time) else { return }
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
        guard accessibility else {
            status = "เปิดสิทธิ์ Accessibility เพื่อส่งคำสั่ง"
            return
        }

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

struct TouchEdgePanel: View {
    @Bindable var model: TouchEdgeModel
    private let indigo = Color(red: 0.73, green: 0.72, blue: 1)
    private let mint = Color(red: 0.52, green: 0.92, blue: 0.77)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 11) {
                Image(systemName: "hand.point.up.left")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(mint)
                    .frame(width: 42, height: 42)
                    .background(mint.opacity(0.14), in: .rect(cornerRadius: 12))
                Text("TouchEdge").font(.system(size: 23, weight: .semibold))
                Spacer()
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power").padding(5)
                }
                .help("ออกจาก TouchEdge")
                .accessibilityLabel("ออกจาก TouchEdge")
            }

            Picker("โหมด", selection: $model.mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(!model.connected)

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    tile("viewfinder", "เลือกพื้นที่แคป", indigo)
                    Button { model.selectApp() } label: {
                        tile("arrow.up.forward.app", model.targetName, indigo)
                    }
                    .buttonStyle(.plain)
                    .help("เลือกแอปสำหรับมุมบนขวา")
                    .accessibilityLabel("เลือกแอปสำหรับมุมบนขวา ตอนนี้เป็น " + model.targetName)
                }
                HStack {
                    Label("ความสว่าง", systemImage: "sun.max")
                    Spacer()
                    Image(systemName: "arrow.up.arrow.down").accessibilityHidden(true)
                    Spacer()
                    Label("เสียง", systemImage: "speaker.wave.2")
                }
                .foregroundStyle(mint)
                .padding(.horizontal, 10)
                .frame(height: 46)
                HStack(spacing: 8) {
                    tile("square.grid.2x2", model.libraryName, indigo)
                    tile("lock", "ล็อกหน้าจอ", indigo)
                }
            }
            .padding(8)
            .background(.black.opacity(0.23), in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.12))
            }

            Text("ปัดขึ้น–ลงที่ริมด้วยนิ้วเดียว หรือแตะเบา ๆ สองครั้งที่มุม")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Label(model.status, systemImage: model.connected ? "waveform.path" : "exclamationmark.circle")
                .foregroundStyle(model.connected ? mint : .orange)
                .font(.callout)

            if model.mode == .preview {
                Text("โหมดทดลองแสดงท่าที่ตรวจเจอเมื่อเปิดแผงนี้")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if model.mode == .active && !model.accessibility {
                Button("เปิดการตั้งค่า Accessibility") { model.requestPermission() }
                Button("ตรวจสอบสิทธิ์อีกครั้ง") { model.refreshPermission() }
                    .buttonStyle(.plain)
                    .font(.caption)
            }
        }
        .padding(18)
        .frame(width: 361)
        .background(Color(red: 0.09, green: 0.10, blue: 0.15))
        .environment(\.colorScheme, .dark)
        .onAppear { model.refreshPermission() }
    }

    private func tile(_ symbol: String, _ title: String, _ tint: Color) -> some View {
        Label(title, systemImage: symbol)
            .font(.callout.weight(.medium))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
            .padding(.horizontal, 10)
            .foregroundStyle(tint)
            .background(tint.opacity(0.12), in: .rect(cornerRadius: 9))
    }
}

@main
struct TouchEdgeApp: App {
    @State private var model = TouchEdgeModel()

    var body: some Scene {
        MenuBarExtra("TouchEdge", systemImage: "hand.point.up.left") {
            TouchEdgePanel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
