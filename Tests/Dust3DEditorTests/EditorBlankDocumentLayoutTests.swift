import AppKit
import SwiftUI
import XCTest

@testable import Dust3DEditor

@MainActor
final class EditorBlankDocumentLayoutTests: XCTestCase {
    /// A blank document must leave room to draw its first node (#718).
    func testBlankDocumentFillsTheWindowHeight() throws {
        let pasteboard = NSPasteboard(name: .init("org.dust3d.tests.blank." + UUID().uuidString))
        defer { pasteboard.releaseGlobally() }
        let size = NSSize(width: 1300, height: 820)
        let host = NSHostingView(
            rootView: EditorRootView(file: .constant(EditorFileDocument()))
                .environment(EditorPasteboard(pasteboard: pasteboard))
                .frame(width: size.width, height: size.height))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer {
            window.contentView = nil
            window.close()
        }
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        host.layoutSubtreeIfNeeded()

        let split = try XCTUnwrap(panes(in: host), "The canvas and preview should share a split view.")
        XCTAssertGreaterThan(split.frame.height, size.height - 100)
        let preview = try XCTUnwrap(split.arrangedSubviews.last)
        let modes = try XCTUnwrap(descendants(of: preview).first { $0 is NSSegmentedControl })
        let modesFrame = modes.convert(modes.bounds, to: split)
        let gap = split.isFlipped ? modesFrame.minY : split.bounds.maxY - modesFrame.maxY
        XCTAssertLessThan(gap, 40, "The preview's controls should stay at the top.")

        if let path = ProcessInfo.processInfo.environment["DUST3D_UI_QA_OUTPUT_DIR"] {
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: path).appendingPathComponent("blank-document.png"))
        }
    }

    /// The split view that holds the canvas and the preview. The inspector adds one of its own around it.
    private func panes(in view: NSView) -> NSSplitView? {
        for child in view.subviews {
            if let inner = panes(in: child) { return inner }
        }
        return view as? NSSplitView
    }

    private func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
