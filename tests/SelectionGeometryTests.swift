import Foundation
import CoreGraphics

@main
struct SelectionGeometryTests {
    static func main() {
        let bounds = CGRect(x:0,y:0,width:800,height:500)
        let forward = SelectionGeometry.selection(from: CGPoint(x:225,y:175), to:CGPoint(x:425,y:300), bounds:bounds)
        let reverse = SelectionGeometry.selection(from: CGPoint(x:425,y:300), to:CGPoint(x:225,y:175), bounds:bounds)
        precondition(forward == reverse, "Reverse dragging changed the selection")
        let retina = SelectionGeometry.pixelRect(selection:forward, viewSize:bounds.size, imageSize:CGSize(width:1600,height:1000))!
        precondition(retina == CGRect(x:450,y:350,width:400,height:250), "Retina coordinate scaling or top-left origin is wrong")
        let standard = SelectionGeometry.pixelRect(selection:forward, viewSize:bounds.size, imageSize:bounds.size)!
        precondition(standard == forward, "1x display scaling is wrong")
        let outside = SelectionGeometry.selection(from:CGPoint(x:-20,y:-10), to:CGPoint(x:900,y:600), bounds:bounds)
        precondition(outside == bounds, "Out-of-bounds drag was not clipped")
        precondition(SelectionGeometry.pixelRect(selection:.zero, viewSize:bounds.size, imageSize:bounds.size) == nil)
        precondition(SelectionGeometry.pixelRect(selection:forward, viewSize:.zero, imageSize:bounds.size) == nil)
        print("PASS: forward/reverse dragging, 1x/2x scaling, bounds clipping, empty input")
    }
}
