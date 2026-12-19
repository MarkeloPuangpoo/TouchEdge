import SwiftUI

@main
struct TouchEdgeApp: App {
    @State private var model = TouchEdgeModel()

    init() {
        PanelFonts.register(in: Bundle.main.resourceURL?.appendingPathComponent("Fonts"))
    }

    var body: some Scene {
        MenuBarExtra("TouchEdge", systemImage: "hand.point.up.left") {
            TouchEdgePanel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
