import XCTest
@testable import HexCore

final class HotKeySuppressionTests: XCTestCase {
    func testToggleStopKeyIsSuppressedButReleaseIsNot() {
        let processor = HotKeyProcessor(hotkey: HotKey(key: .t, modifiers: [.control]))
        XCTAssertTrue(processor.shouldSuppressStopEvent(KeyEvent(key: .t, modifiers: [.control])))
        XCTAssertFalse(processor.shouldSuppressStopEvent(KeyEvent(key: nil, modifiers: [.control])))
        XCTAssertFalse(processor.shouldSuppressStopEvent(KeyEvent(key: .t, modifiers: [])))
        XCTAssertFalse(processor.shouldSuppressStopEvent(KeyEvent(key: .a, modifiers: [.control])))
    }

    func testModifierOnlyReleaseIsNotSuppressed() {
        let processor = HotKeyProcessor(hotkey: HotKey(key: nil, modifiers: [.option]))
        XCTAssertFalse(processor.shouldSuppressStopEvent(KeyEvent(key: nil, modifiers: [.option])))
    }
}
