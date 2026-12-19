import AppKit
import CoreText
import SwiftUI

private enum PanelColor {
    static let background = rgb(0x171A17)
    static let surface = rgb(0x1D211D)
    static let rail = rgb(0x2A3027)
    static let border = rgb(0x383D35)
    static let primary = rgb(0xF2F3E9)
    static let secondary = rgb(0xA9B0A3)
    static let subdued = rgb(0x858E81)
    static let accent = rgb(0xD9F77B)
    static let mark = rgb(0x384629)
    static let onAccent = rgb(0x222A18)
    static let warning = rgb(0xEAC392)

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum PanelFonts {
    enum Weight: String {
        case regular = "Regular"
        case medium = "Medium"
        case semibold = "SemiBold"
    }

    static let names = [
        "Geist-Medium", "Geist-SemiBold",
        "IBMPlexSansThai-Regular", "IBMPlexSansThai-Medium", "IBMPlexSansThai-SemiBold"
    ]

    static func register(in directory: URL?) {
        guard let directory else { return }
        for name in names {
            let url = directory.appendingPathComponent(name + ".ttf")
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func thai(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        .custom("IBMPlexSansThai-" + weight.rawValue, fixedSize: size)
    }

    static func title(_ size: CGFloat) -> Font {
        .custom("Geist-SemiBold", fixedSize: size)
    }
}

struct TouchEdgePanel: View {
    let model: TouchEdgeModel

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.bottom, 14)
            modeSelector
                .padding(.bottom, 5)
            HStack {
                Text("แทร็กแพด").font(PanelFonts.thai(13, .semibold))
                Spacer()
                Text("ปัดขึ้น–ลงที่ริมด้วยนิ้วเดียว")
                    .font(PanelFonts.thai(11))
                    .foregroundStyle(PanelColor.secondary)
            }
            .frame(height: 22, alignment: .top)
            .padding(.bottom, 6)

            trackpad
                .padding(.bottom, 15)
            Rectangle()
                .fill(PanelColor.border)
                .frame(height: 1)
                .accessibilityHidden(true)
            footer
                .padding(.top, 14)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, model.needsAccessibility ? 16 : 20)
        .frame(width: 372)
        .foregroundStyle(PanelColor.primary)
        .background(PanelColor.background, in: .rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(PanelColor.border)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
        .onAppear { model.refreshPermission() }
    }

    private var header: some View {
        HStack(spacing: 9) {
            Canvas { context, _ in
                let strokes = [
                    CGRect(x: 8.5, y: 11.22, width: 2.21, height: 11.56),
                    CGRect(x: 23.29, y: 11.22, width: 2.21, height: 11.56),
                    CGRect(x: 12.58, y: 11.22, width: 4.42, height: 2.21),
                    CGRect(x: 17, y: 20.57, width: 4.42, height: 2.21)
                ]
                for stroke in strokes {
                    context.fill(Path(roundedRect: stroke, cornerRadius: 1), with: .color(PanelColor.accent))
                }
            }
            .frame(width: 34, height: 34)
            .background(PanelColor.mark, in: .rect(cornerRadius: 10))
            .accessibilityHidden(true)

            Text("TouchEdge")
                .font(PanelFonts.title(21))
                .tracking(-0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { NSApp.terminate(nil) } label: {
                Image(systemName: "power")
                    .font(.system(size: 15))
                    .foregroundStyle(PanelColor.secondary)
                    .frame(width: 32, height: 32)
                    .background(PanelColor.surface, in: .rect(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(PanelColor.border) }
            }
            .buttonStyle(.plain)
            .help("ออกจาก TouchEdge")
            .accessibilityLabel("ออกจาก TouchEdge")
        }
        .frame(height: 34)
    }

    private var modeSelector: some View {
        HStack(spacing: 0) {
            ForEach(Mode.allCases, id: \.self) { mode in
                let selected = model.mode == mode
                Button { model.mode = mode } label: {
                    Text(mode.rawValue)
                        .font(PanelFonts.thai(13, selected ? .semibold : .medium))
                        .foregroundStyle(selected ? PanelColor.onAccent : PanelColor.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(selected ? PanelColor.accent : .clear, in: .rect(cornerRadius: 6))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(PanelColor.surface, in: .rect(cornerRadius: 9))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("โหมด")
        .disabled(!model.connected)
    }

    private var trackpad: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(PanelColor.surface)
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(PanelColor.border) }

            Canvas { context, size in
                let left: CGFloat = 8
                let right = size.width - 8
                let top: CGFloat = 8
                let bottom = size.height - 8
                var path = Path()
                for (x, dx) in [(left, 1.0), (right, -1.0)] {
                    for (y, dy) in [(top, 1.0), (bottom, -1.0)] {
                        path.move(to: CGPoint(x: x, y: y + 8 * dy))
                        path.addLine(to: CGPoint(x: x, y: y))
                        path.addLine(to: CGPoint(x: x + 8 * dx, y: y))
                    }
                }
                context.stroke(path, with: .color(PanelColor.subdued), lineWidth: 1)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            HStack(spacing: 0) {
                rail(.brightness)
                Spacer(minLength: 0)
                rail(.volume)
            }
            .padding(.horizontal, 1)

            Text("ใช้ตามปกติ")
                .font(PanelFonts.thai(11))
                .foregroundStyle(PanelColor.subdued)

            VStack(spacing: 113) {
                HStack(alignment: .top) {
                    corner(.topLeft, "เลือกพื้นที่แคป")
                    Spacer(minLength: 0)
                    Button(action: model.selectApp) {
                        corner(.topRight, model.targetName)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("เลือกแอปสำหรับมุมบนขวา • " + model.targetName)
                    .accessibilityLabel("เลือกแอปสำหรับมุมบนขวา")
                    .accessibilityValue(model.targetName)
                }
                HStack(alignment: .top) {
                    corner(.bottomLeft, "เปิดรายการแอป")
                    Spacer(minLength: 0)
                    corner(.bottomRight, "ล็อกหน้าจอ")
                }
            }
            .padding(.horizontal, 15)
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 13)
        }
        .frame(height: 227)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("แผนผังท่าทาง")
    }

    private func corner(_ corner: Corner, _ title: String) -> some View {
        let selected = model.lastGesture == .doubleTap(corner)
        return VStack(alignment: .leading, spacing: 1) {
            Text("แตะสองครั้ง")
                .font(PanelFonts.thai(10, .medium))
                .foregroundStyle(PanelColor.secondary)
                .frame(height: 15)
            HStack(spacing: 6) {
                Text(title)
                    .font(title.allSatisfy(\.isASCII) ? PanelFonts.title(14) : PanelFonts.thai(14, .semibold))
                    .lineLimit(1)
                if corner == .topRight {
                    Text("↗")
                        .font(.custom("Geist-Medium", fixedSize: 13))
                        .foregroundStyle(PanelColor.accent)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 24)
        }
        .foregroundStyle(selected ? PanelColor.accent : PanelColor.primary)
        .frame(width: (corner == .topRight || corner == .bottomRight) ? 117 : 150, height: 50, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    private func rail(_ edge: Edge) -> some View {
        let brightness = edge == .brightness
        let selected = model.lastGesture == .step(edge, up: true) || model.lastGesture == .step(edge, up: false)
        let title = Text(brightness ? "ความสว่าง" : "เสียง")
            .font(PanelFonts.thai(12, .medium))
            .foregroundStyle(selected ? PanelColor.accent : PanelColor.primary)
        return HStack(spacing: 11) {
            if !brightness { title }
            Text("↕")
                .font(.custom("Geist-Medium", fixedSize: 21))
                .foregroundStyle(selected ? PanelColor.onAccent : PanelColor.secondary)
                .frame(width: 32, height: 103)
                .background(selected ? PanelColor.accent : PanelColor.rail, in: .rect(cornerRadius: 4))
                .accessibilityHidden(true)
            if brightness { title }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("ปัดขึ้นหรือลงด้วยนิ้วเดียว")
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                let warning = !model.connected || model.needsAccessibility
                Circle()
                    .fill(warning ? PanelColor.warning : model.lastGesture == nil ? PanelColor.subdued : PanelColor.accent)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(model.panelStatus)
                    .font(PanelFonts.thai(model.needsAccessibility ? 12 : 13, .semibold))
                    .foregroundStyle(warning ? PanelColor.warning : model.lastGesture == nil ? PanelColor.primary : PanelColor.accent)
                    .lineLimit(1)
                    .help(model.panelStatus)
                    .accessibilityIdentifier("gestureStatus")
                if model.connected && model.mode == .preview {
                    Spacer(minLength: 4)
                    Text("ทดลองโดยงดส่งคำสั่ง")
                        .font(PanelFonts.thai(11))
                        .foregroundStyle(PanelColor.secondary)
                        .fixedSize()
                }
            }
            .frame(height: 20)

            if model.needsAccessibility {
                HStack(spacing: 12) {
                    Button(action: model.requestPermission) {
                        Text("เปิดการตั้งค่า Accessibility ↗")
                            .font(PanelFonts.thai(12, .medium))
                            .frame(width: 205, height: 33)
                            .background(PanelColor.rail, in: .rect(cornerRadius: 7))
                            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(PanelColor.border) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("เปิดการตั้งค่า Accessibility")
                    Button(action: model.refreshPermission) {
                        Text("ตรวจอีกครั้ง")
                            .font(PanelFonts.thai(11, .medium))
                            .foregroundStyle(PanelColor.secondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 33)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("ตรวจสอบสิทธิ์ Accessibility อีกครั้ง")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
