import Foundation

private struct Frame {
    let time: Double
    let sample: TouchSample?
    let count: Int

    static func touch(
        _ time: Double, _ x: Double, _ y: Double, id: Int32 = 1, count: Int = 1
    ) -> Self {
        Self(time: time, sample: TouchSample(id: id, x: x, y: y), count: count)
    }

    static func lift(_ time: Double) -> Self {
        Self(time: time, sample: nil, count: 0)
    }
}

private struct GestureCase {
    let name: String
    let frames: [Frame]
    let expected: [Int: Gesture]

    init(_ name: String, _ frames: [Frame], expected: [Int: Gesture] = [:]) {
        self.name = name
        self.frames = frames
        self.expected = expected
    }

    func run() -> Bool {
        var recognizer = GestureRecognizer()
        var passed = true

        for (index, frame) in frames.enumerated() {
            let actual = recognizer.process(frame.sample, count: frame.count, time: frame.time)
            let wanted = expected[index]
            if actual != wanted {
                print("FAIL \(name), frame \(index + 1): expected \(String(describing: wanted)), got \(String(describing: actual))")
                passed = false
            }
        }

        if passed { print("PASS \(name)") }
        return passed
    }
}

@main
enum GestureTests {
    static func main() {
        let corners: [(Corner, Double, Double)] = [
            (.topLeft, 0.05, 0.94),
            (.topRight, 0.95, 0.94),
            (.bottomLeft, 0.05, 0.06),
            (.bottomRight, 0.95, 0.06)
        ]
        let cornerCases = corners.map { corner, x, y in
            GestureCase("Double tap at \(corner.rawValue)", [
                .touch(0, x, y), .lift(0.07),
                .touch(0.22, x, y, id: 2), .lift(0.28)
            ], expected: [3: .doubleTap(corner)])
        }

        let swipes: [(String, Double, Double, Double, Edge, Bool)] = [
            ("left up", 0.05, 0.40, 0.51, .brightness, true),
            ("left down", 0.05, 0.60, 0.49, .brightness, false),
            ("right up", 0.95, 0.40, 0.51, .volume, true),
            ("right down", 0.95, 0.60, 0.49, .volume, false)
        ]
        let swipeCases = swipes.map { name, x, startY, endY, edge, up in
            GestureCase("Swipe \(name)", [
                .touch(0, x, startY),
                .touch(0.04, x, startY + (up ? 0.02 : -0.02)),
                .touch(0.12, x, endY), .lift(0.18)
            ], expected: [2: .step(edge, up: up)])
        }

        let otherCases: [GestureCase] = [
            GestureCase("A swipe starting in a corner only adjusts brightness", [
                .touch(0, 0.05, 0.95), .lift(0.06),
                .touch(0.16, 0.05, 0.95, id: 2),
                .touch(0.20, 0.05, 0.88, id: 2),
                .touch(0.25, 0.05, 0.81, id: 2), .lift(0.27),
                .touch(0.35, 0.05, 0.95, id: 3), .lift(0.40)
            ], expected: [3: .step(.brightness, up: false), 4: .step(.brightness, up: false)]),
            GestureCase("A diagonal drag along an edge is ignored", [
                .touch(0, 0.04, 0.43), .touch(0.10, 0.10, 0.49), .lift(0.16)
            ]),
            GestureCase("Dragging from the center into an edge is ignored", [
                .touch(0, 0.50, 0.45), .touch(0.08, 0.08, 0.47),
                .touch(0.16, 0.06, 0.62), .lift(0.22)
            ]),
            GestureCase("A single tap is ignored", [
                .touch(0, 0.05, 0.94), .lift(0.07), .lift(0.55)
            ]),
            GestureCase("Taps in different corners do not pair", [
                .touch(0, 0.05, 0.94), .lift(0.07),
                .touch(0.22, 0.05, 0.06, id: 2), .lift(0.29)
            ]),
            GestureCase("Two taps outside the time window do not pair", [
                .touch(0, 0.05, 0.94), .lift(0.07),
                .touch(0.50, 0.05, 0.94, id: 2), .lift(0.56)
            ]),
            GestureCase("A held touch cannot become the first tap", [
                .touch(0, 0.05, 0.94), .lift(0.35),
                .touch(0.48, 0.05, 0.94, id: 2), .lift(0.54)
            ]),
            GestureCase("A second finger cancels the gesture until all fingers lift", [
                .touch(0, 0.95, 0.46), .touch(0.04, 0.94, 0.48, id: 2, count: 2),
                .touch(0.11, 0.95, 0.60), .lift(0.20),
                .touch(0.30, 0.95, 0.44, id: 3), .touch(0.39, 0.95, 0.52, id: 3), .lift(0.45)
            ], expected: [5: .step(.volume, up: true)]),
            GestureCase("Multi-touch clears a pending corner tap", [
                .touch(0, 0.95, 0.94), .lift(0.06),
                .touch(0.12, 0.95, 0.94, id: 2, count: 2), .lift(0.16),
                .touch(0.24, 0.95, 0.94, id: 3), .lift(0.30)
            ])
        ]

        let cases = cornerCases + swipeCases + otherCases
        let failed = cases.map { $0.run() }.filter { !$0 }.count
        print("\(cases.count - failed)/\(cases.count) gesture cases passed")
        if failed > 0 { exit(EXIT_FAILURE) }
    }
}
