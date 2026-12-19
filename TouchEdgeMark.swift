import SwiftUI

struct TouchEdgeMark: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / 20, rect.height / 16)
        let x = rect.midX - 10 * scale
        let y = rect.midY - 8 * scale
        let segments = [
            CGRect(x: 0, y: 0, width: 3, height: 16),
            CGRect(x: 17, y: 0, width: 3, height: 16),
            CGRect(x: 5, y: 0, width: 6, height: 3),
            CGRect(x: 9, y: 13, width: 6, height: 3)
        ]

        var path = Path()
        for segment in segments {
            path.addRoundedRect(
                in: CGRect(x: x + segment.minX * scale, y: y + segment.minY * scale,
                           width: segment.width * scale, height: segment.height * scale),
                cornerSize: CGSize(width: 1.1 * scale, height: 1.1 * scale)
            )
        }
        return path
    }
}
