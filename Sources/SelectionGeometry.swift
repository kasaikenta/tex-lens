import Foundation
import CoreGraphics

/// View coordinates are top-left based; CGImage crop coordinates use the same origin.
enum SelectionGeometry {
    static func selection(from first: CGPoint, to last: CGPoint, bounds: CGRect) -> CGRect {
        CGRect(x: min(first.x, last.x), y: min(first.y, last.y),
               width: abs(last.x-first.x), height: abs(last.y-first.y)).intersection(bounds)
    }
    static func pixelRect(selection: CGRect, viewSize: CGSize, imageSize: CGSize) -> CGRect? {
        guard viewSize.width > 0, viewSize.height > 0 else { return nil }
        let clipped = selection.intersection(CGRect(origin: .zero, size: viewSize))
        guard !clipped.isEmpty, !clipped.isNull else { return nil }
        let sx = imageSize.width/viewSize.width, sy = imageSize.height/viewSize.height
        return CGRect(x: clipped.minX*sx, y: clipped.minY*sy,
                      width: clipped.width*sx, height: clipped.height*sy).integral
            .intersection(CGRect(origin: .zero, size: imageSize))
    }
}
