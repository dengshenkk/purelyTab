import Cocoa
import XCTest
@testable import PurelyTab

final class WindowManagerTests: XCTestCase {
    override func tearDown() {
        WindowHistoryManager.shared.clear()
        super.tearDown()
    }

    func testSameAppListKeepsRemainingWindowAfterClosingAnotherWindow() {
        let pid: pid_t = 123456
        var snapshot = [makeCGWindow(id: 1, pid: pid), makeCGWindow(id: 2, pid: pid)]
        let manager = WindowManager(windowListProvider: { _ in snapshot }, bundleIdentifierProvider: { _ in nil })

        manager.updateWindowList(frontmostPid: pid, forceRefresh: true)
        XCTAssertEqual(Set(manager.getWindowsForApp(processId: pid).map(\.id)), [1, 2])

        snapshot.removeFirst()
        manager.updateWindowList(frontmostPid: pid, forceRefresh: true)

        XCTAssertEqual(manager.getWindowsForApp(processId: pid).map(\.id), [2])
    }

    func testSameAppListDoesNotIncludeAnotherProcessWithTheSameOwnerName() {
        let snapshot = [makeCGWindow(id: 1, pid: 123456), makeCGWindow(id: 2, pid: 123457)]
        let manager = WindowManager(windowListProvider: { _ in snapshot }, bundleIdentifierProvider: { _ in nil })

        manager.updateWindowList(forceRefresh: true)

        XCTAssertEqual(manager.getWindowsForApp(processId: 123456).map(\.id), [1])
    }

    func testSameAppListIsEmptyAfterClosingLastWindow() {
        let pid: pid_t = 123456
        var snapshot = [makeCGWindow(id: 1, pid: pid)]
        let manager = WindowManager(windowListProvider: { _ in snapshot }, bundleIdentifierProvider: { _ in nil })
        manager.updateWindowList(frontmostPid: pid, forceRefresh: true)
        XCTAssertEqual(manager.getWindowsForApp(processId: pid).map(\.id), [1])

        snapshot = []
        manager.updateWindowList(frontmostPid: pid, forceRefresh: true)

        XCTAssertTrue(manager.getWindowsForApp(processId: pid).isEmpty)
    }

    func testSameAppListIncludesOtherProcessesWithTheSameBundleIdentifier() {
        let snapshot = [makeCGWindow(id: 1, pid: 123456), makeCGWindow(id: 2, pid: 123457),
                        makeCGWindow(id: 3, pid: 123458)]
        let manager = WindowManager(windowListProvider: { _ in snapshot }, bundleIdentifierProvider: { pid in
            pid == 123458 ? "com.example.other" : "com.example.app"
        })
        manager.updateWindowList(forceRefresh: true)

        XCTAssertEqual(Set(manager.getWindowsForApp(processId: 123456).map(\.id)), [1, 2])
    }

    private func makeCGWindow(id: CGWindowID, pid: pid_t) -> [String: Any] {
        [
            kCGWindowNumber as String: id,
            kCGWindowOwnerPID as String: pid,
            kCGWindowOwnerName as String: "Example",
            kCGWindowName as String: "Document \(id)",
            kCGWindowLayer as String: 0,
            kCGWindowBounds as String: ["X": CGFloat(0), "Y": CGFloat(0),
                                       "Width": CGFloat(800), "Height": CGFloat(600)]
        ]
    }
}
