import AppKit
import SwiftUI

@main
struct TouchEdgeApp: App {
    @State private var model = TouchEdgeModel()

    init() {
        PanelFonts.register(in: Bundle.main.resourceURL?.appendingPathComponent("Fonts"))
    }

    var body: some Scene {
        MenuBarExtra {
            TouchEdgePanel(model: model)
        } label: {
            Image(nsImage: Self.menuBarIcon)
                .accessibilityLabel("TouchEdge")
        }
        .menuBarExtraStyle(.window)
    }

    private static let menuBarIcon: NSImage = {
        let icon = NSImage(size: NSSize(width: 18, height: 16), flipped: true) { frame in
            NSColor.black.setFill()
            NSGraphicsContext.current?.cgContext.addPath(
                TouchEdgeMark().path(in: frame.insetBy(dx: 0.5, dy: 1.2)).cgPath
            )
            NSGraphicsContext.current?.cgContext.fillPath()
            return true
        }
        icon.isTemplate = true
        icon.accessibilityDescription = "TouchEdge"
        return icon
    }()
}
