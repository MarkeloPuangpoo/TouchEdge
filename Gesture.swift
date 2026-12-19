import Foundation

enum Corner: String, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
}

enum Edge {
    case brightness, volume
}

enum Gesture: Equatable {
    case step(Edge, up: Bool)
    case doubleTap(Corner)
}

struct TouchSample: Sendable {
    let id: Int32
    let x: Double
    let y: Double
}

struct GestureRecognizer {
    static let edgeWidth = 0.11
    static let cornerHeight = 0.19
    private static let stepSize = 0.045
    private static let tapSlop = 0.032

    private struct Contact {
        let origin: TouchSample
        let time: Double
        var stepY: Double
        var tapPossible = true
        var sliding = false

        var edge: Edge? {
            if origin.x <= GestureRecognizer.edgeWidth { return .brightness }
            if origin.x >= 1 - GestureRecognizer.edgeWidth { return .volume }
            return nil
        }

        var corner: Corner? {
            guard let edge else { return nil }
            if origin.y >= 1 - GestureRecognizer.cornerHeight {
                return edge == .brightness ? .topLeft : .topRight
            }
            if origin.y <= GestureRecognizer.cornerHeight {
                return edge == .brightness ? .bottomLeft : .bottomRight
            }
            return nil
        }
    }

    private var contact: Contact?
    private var previousTap: (corner: Corner, time: Double)?
    private var waitForLift = false

    mutating func process(_ sample: TouchSample?, count: Int, time: Double) -> Gesture? {
        if count == 0 {
            waitForLift = false
            defer { contact = nil }
            guard let contact else { return nil }
            guard contact.tapPossible, time - contact.time <= 0.22,
                  let corner = contact.corner else {
                previousTap = nil
                return nil
            }
            if let previousTap, previousTap.corner == corner,
               (0.045...0.33).contains(contact.time - previousTap.time) {
                self.previousTap = nil
                return .doubleTap(corner)
            }
            previousTap = (corner, time)
            return nil
        }

        guard !waitForLift else { return nil }
        guard count == 1, let sample,
              (-0.02...1.02).contains(sample.x), (-0.02...1.02).contains(sample.y) else {
            cancelUntilLift()
            return nil
        }

        guard var contact else {
            self.contact = Contact(origin: sample, time: time, stepY: sample.y)
            return nil
        }
        guard contact.origin.id == sample.id else {
            cancelUntilLift()
            return nil
        }

        let dx = abs(sample.x - contact.origin.x)
        let dy = abs(sample.y - contact.origin.y)
        if hypot(dx, dy) > Self.tapSlop { contact.tapPossible = false }
        defer { self.contact = contact }

        guard let edge = contact.edge else { return nil }
        let distanceFromEdge = edge == .brightness ? sample.x : 1 - sample.x
        guard distanceFromEdge <= Self.edgeWidth + 0.035 else {
            contact.tapPossible = false
            contact.stepY = sample.y
            return nil
        }

        if !contact.sliding {
            guard dy >= Self.stepSize, dy >= 1.5 * dx else { return nil }
            contact.sliding = true
            previousTap = nil
        }
        let delta = sample.y - contact.stepY
        guard abs(delta) >= Self.stepSize else { return nil }
        contact.stepY = sample.y
        return .step(edge, up: delta > 0)
    }

    private mutating func cancelUntilLift() {
        contact = nil
        previousTap = nil
        waitForLift = true
    }
}
