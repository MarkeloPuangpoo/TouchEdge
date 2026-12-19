import AppKit
import SwiftUI

@main
@MainActor
enum PanelTests {
    private static var failures = 0

    static func main() throws {
        let suite = "TouchEdge.PanelTests." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else { exit(EXIT_FAILURE) }
        let output = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0, isDirectory: true) }
        if let output { try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true) }
        try run(defaults, snapshots: output)
        defaults.removePersistentDomain(forName: suite)
        if failures > 0 { exit(EXIT_FAILURE) }
        print("Panel states, app selection and layout passed")
    }

    private static func run(_ defaults: UserDefaults, snapshots: URL?) throws {
        PanelFonts.register(in: URL(fileURLWithPath: "Resources/Fonts", isDirectory: true))
        for name in PanelFonts.names {
            check(NSFont(name: name, size: 14) != nil, "Load bundled font \(name)")
        }

        var granted = false
        let model = TouchEdgeModel(defaults: defaults, connected: true, checkAccessibility: { granted })
        check(model.mode == .preview && model.panelStatus == "รอท่าทาง", "Launch in preview")
        check(model.targetName == "Calculator", "Default target is Calculator")
        try render(model, name: "preview", height: 430, to: snapshots)

        let swipes: [(Double, Double, Double, Edge, Bool, String)] = [
            (0.05, 0.4, 0.52, .brightness, true, "เพิ่มความสว่าง"),
            (0.05, 0.6, 0.48, .brightness, false, "ลดความสว่าง"),
            (0.95, 0.4, 0.52, .volume, true, "เพิ่มเสียง"),
            (0.95, 0.6, 0.48, .volume, false, "ลดเสียง")
        ]
        for (x, firstY, secondY, edge, up, text) in swipes {
            swipe(model, x: x, from: firstY, to: secondY)
            check(model.lastGesture == .step(edge, up: up) && model.panelStatus == text, "Present \(text)")
            if edge == .volume && up { try render(model, name: "detected", height: 430, to: snapshots) }
        }

        let taps: [(Corner, Double, Double, String)] = [
            (.topLeft, 0.05, 0.94, "เลือกพื้นที่แคป"),
            (.topRight, 0.95, 0.94, "เปิด Calculator"),
            (.bottomLeft, 0.05, 0.06, "เปิด " + model.libraryName),
            (.bottomRight, 0.95, 0.06, "ล็อกหน้าจอ")
        ]
        for (corner, x, y, text) in taps {
            model.receive(TouchSample(id: 1, x: x, y: y), count: 1, time: 1)
            model.receive(nil, count: 0, time: 1.06)
            model.receive(TouchSample(id: 2, x: x, y: y), count: 1, time: 1.20)
            model.receive(nil, count: 0, time: 1.26)
            check(model.lastGesture == .doubleTap(corner) && model.panelStatus == text, "Present \(corner.rawValue)")
            if corner == .topLeft { try render(model, name: "corner", height: 430, to: snapshots) }
        }

        model.mode = .off
        swipe(model, x: 0.95, from: 0.4, to: 0.52)
        check(model.lastGesture == nil && model.panelStatus == "พักการตรวจจับ", "Off clears and ignores gestures")
        try render(model, name: "off", height: 430, to: snapshots)

        model.mode = .active
        check(model.needsAccessibility && model.panelStatus == "ต้องเปิดสิทธิ์สำหรับคำสั่งระบบ", "Show missing permission")
        try render(model, name: "permission", height: 471, to: snapshots)
        swipe(model, x: 0.95, from: 0.4, to: 0.52)
        check(model.needsAccessibility && model.lastGesture == .step(.volume, up: true), "Detect gesture while permission is missing")
        check(model.panelStatus == "เพิ่มเสียง", "Keep the gesture name visible alongside permission controls")

        granted = true
        model.refreshPermission()
        check(!model.needsAccessibility, "Refresh granted permission")
        model.mode = .preview
        check(model.lastGesture == nil && model.panelStatus == "รอท่าทาง", "Returning to preview clears the highlight")

        let disconnected = TouchEdgeModel(defaults: defaults, connected: false, checkAccessibility: { false })
        swipe(disconnected, x: 0.95, from: 0.4, to: 0.52)
        check(disconnected.lastGesture == nil && disconnected.panelStatus == "เชื่อมต่อแทร็กแพดไม่ได้", "Show disconnected status")
        try render(disconnected, name: "disconnected", height: 430, to: snapshots)

        let target = URL(fileURLWithPath: "/Applications/An Example With a Deliberately Long App Name.app")
        model.finishAppSelection(.cancel, url: target)
        check(model.targetName == "Calculator", "Cancel preserves the selection")
        model.finishAppSelection(.OK, url: nil)
        check(model.targetName == "Calculator", "An empty selection preserves the target")
        model.finishAppSelection(.OK, url: target)
        check(model.target == target, "Confirm changes the target")
        let restarted = TouchEdgeModel(defaults: defaults, connected: true, checkAccessibility: { false })
        check(restarted.target == target && restarted.mode == .preview, "Restore the target and start in preview")
        try render(restarted, name: "long-app-name", height: 430, to: snapshots)
    }

    private static func swipe(_ model: TouchEdgeModel, x: Double, from y: Double, to endY: Double) {
        model.receive(TouchSample(id: 1, x: x, y: y), count: 1, time: 0)
        model.receive(TouchSample(id: 1, x: x, y: endY), count: 1, time: 0.12)
        model.receive(nil, count: 0, time: 0.2)
    }

    private static func render(_ model: TouchEdgeModel, name: String, height: Int, to directory: URL?) throws {
        let renderer = ImageRenderer(content: TouchEdgePanel(model: model))
        renderer.scale = 2
        guard let image = renderer.cgImage else {
            check(false, "Render \(name)")
            return
        }
        check(image.width == 744 && image.height == height * 2, "Layout size for \(name): \(image.width) × \(image.height)")
        if let directory {
            guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        }
    }

    private static func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        let passed = condition()
        print("\(passed ? "PASS" : "FAIL") \(name)")
        if !passed { failures += 1 }
    }
}
