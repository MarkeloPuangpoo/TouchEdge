// Build with swiftc TouchEdgeMark.swift Scripts/GenerateAppIcon.swift -o generate-icon.
// Run generate-icon with the path to a .iconset, then convert it with iconutil -c icns.
import AppKit
import SwiftUI

private struct AppIcon: View {
    private let graphite = Color(red: 0.075, green: 0.09, blue: 0.076)
    private let slate = Color(red: 0.19, green: 0.22, blue: 0.18)
    private let olive = Color(red: 0.22, green: 0.27, blue: 0.16)
    private let lime = Color(red: 0.85, green: 0.97, blue: 0.48)

    var body: some View {
        ZStack {
            let tile = RoundedRectangle(cornerRadius: 188)
            tile
                .fill(.linearGradient(colors: [slate, graphite], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    tile.strokeBorder(
                        .linearGradient(colors: [.white.opacity(0.29), .white.opacity(0.05), .black.opacity(0.65)],
                                        startPoint: .top, endPoint: .bottom),
                        lineWidth: 6
                    )
                }
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.32), radius: 32, y: 23)

            RoundedRectangle(cornerRadius: 120)
                .fill(.linearGradient(colors: [graphite, olive], startPoint: .top, endPoint: .bottomTrailing))
                .strokeBorder(.white.opacity(0.09), lineWidth: 3)
                .frame(width: 606, height: 526)

            TouchEdgeMark()
                .fill(.linearGradient(colors: [Color(red: 0.91, green: 1, blue: 0.62), lime],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 368, height: 294)
                .shadow(color: lime.opacity(0.22), radius: 13, y: 2)
        }
        .frame(width: 1024, height: 1024)
    }
}

@main
@MainActor
enum GenerateAppIcon {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            print("Usage: generate-icon PATH.iconset")
            exit(EXIT_FAILURE)
        }
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        for pointSize in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let renderer = ImageRenderer(content: AppIcon())
                renderer.scale = CGFloat(pointSize * scale) / 1024
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                let suffix = scale == 2 ? "@2x" : ""
                let file = "icon_\(pointSize)x\(pointSize)\(suffix).png"
                try png.write(to: directory.appendingPathComponent(file))
            }
        }
    }
}
