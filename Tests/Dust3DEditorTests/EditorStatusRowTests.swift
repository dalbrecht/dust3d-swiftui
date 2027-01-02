import SwiftUI
import XCTest

@testable import Dust3DEditor

@MainActor
final class EditorStatusRowTests: XCTestCase {
    /// A row that grows during an edit resizes the canvas, which cancels add mode before the click lands (#719).
    func testHeightStaysTheSameDuringAnEdit() {
        func height(isWorking: Bool, isMovingOrigin: Bool = false) -> CGFloat {
            NSHostingView(
                rootView: EditorStatusRow(nodeCount: 12, isWorking: isWorking, isMovingOrigin: isMovingOrigin)
            ).fittingSize.height
        }
        let idle = height(isWorking: false)
        XCTAssertGreaterThan(idle, 0)
        XCTAssertEqual(height(isWorking: true), idle)
        XCTAssertEqual(height(isWorking: false, isMovingOrigin: true), idle)
    }
}
