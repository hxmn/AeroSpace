@testable import AppBundle
import AppKit
import Testing

@MainActor
@Suite(.serializedGlobally)
struct ClosedWindowsCacheTest {
    init() {
        setUpWorkspacesForTests()
        resetClosedWindowsCache()
    }

    @Test func testSingleWindowBlinkDoesntSwitchWorkspace() async throws {
        let (a, b, blinking) = cacheWorldWhileAIsVisibleThenFocusB()
        #expect(try await restoreClosedWindowsCacheIfNeeded(newlyDetectedWindow: blinking))
        #expect(mainMonitorInfo.visibleWorkspace === b)
        #expect(blinking.nodeWorkspace === a) // The layout is still restored
    }

    @Test func testVisibleWorkspaceIsRestoredOnceAfterAllWindowsDied() async throws {
        let (a, b, blinking) = cacheWorldWhileAIsVisibleThenFocusB()
        onAllWindowsDied()
        #expect(try await restoreClosedWindowsCacheIfNeeded(newlyDetectedWindow: blinking))
        #expect(mainMonitorInfo.visibleWorkspace === a)

        #expect(mainMonitorInfo.setVisibleWorkspace(b))
        #expect(try await restoreClosedWindowsCacheIfNeeded(newlyDetectedWindow: blinking))
        #expect(mainMonitorInfo.visibleWorkspace === b)
    }

    @Test func testUnresponsiveAppIsNotDeadWindow() {
        #expect(AxWindowLiveness(.success, 1) == .alive)
        #expect(AxWindowLiveness(.cannotComplete, 0) == .unresponsive)
        #expect(AxWindowLiveness(.invalidUIElement, 0) == .dead(.invalidUIElement))
        #expect(AxWindowLiveness(.success, kCGNullWindowID) == .dead(.success))
    }

    private func cacheWorldWhileAIsVisibleThenFocusB() -> (a: Workspace, b: Workspace, blinking: Window) {
        let a = Workspace.getOrCreate(byName: "a")
        let b = Workspace.getOrCreate(byName: "b")
        let blinking = TestWindow.new(id: 1, parent: a.rootTilingContainer)
        TestWindow.new(id: 2, parent: b.rootTilingContainer)
        #expect(a.focusWorkspace())
        cacheClosedWindowIfNeeded()
        #expect(b.focusWorkspace())
        return (a, b, blinking)
    }
}
