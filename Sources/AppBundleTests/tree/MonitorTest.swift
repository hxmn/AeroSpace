@testable import AppBundle
import AppKit
import Common
import Testing

@MainActor
@Suite(.serializedGlobally)
struct MonitorTest {
    init() { setUpWorkspacesForTests() }

    @Test func testSwitchBetweenSingleMonitorsOfDifferentSize() async throws {
        let external = monitorInfo(name: "External", width: 2560, height: 1440)
        let builtIn = monitorInfo(name: "Built-in", width: 1728, height: 1080, menuBarHeight: 30)
        let workspace = globalFocus.workspace
        let window = TestWindow.new(id: 1, parent: workspace.rootTilingContainer)

        try await withMonitors([external]) {
            try await workspace.layoutWorkspace()
            assertEquals(try await window.getAxRect(.cancellable)?.width, 2560)
        }
        try await withMonitors([builtIn]) {
            assertEquals(workspace.workspaceMonitorInfo.name, "Built-in")
            assertEquals(workspace.workspaceMonitorInfo.rect.size, builtIn.rect.size)
            #expect(mainMonitorInfo.visibleWorkspace === workspace)
            #expect(window.nodeWorkspace === workspace)

            try await workspace.layoutWorkspace()
            let rect = try await window.getAxRect(.cancellable)
            assertEquals(rect?.topLeftCorner, Point(x: 0, y: 30))
            assertEquals(rect?.width, 1728)
        }
    }

    @Test func testVisibleRectChange() async throws {
        let workspace = globalFocus.workspace
        try await withMonitors([monitorInfo(name: "Monitor", width: 1920, height: 1080)]) {
            assertEquals(workspace.workspaceMonitorInfo.visibleRect.height, 1080)
        }
        try await withMonitors([monitorInfo(name: "Monitor", width: 1920, height: 1080, menuBarHeight: 30)]) {
            assertEquals(workspace.workspaceMonitorInfo.rect.height, 1080)
            assertEquals(workspace.workspaceMonitorInfo.visibleRect.topLeftCorner, Point(x: 0, y: 30))
            assertEquals(workspace.workspaceMonitorInfo.visibleRect.height, 1050)
        }
    }

    @Test func testOnlyOneOfTwoMonitorsChanges() async throws {
        let left = monitorInfo(name: "Left", width: 1920, height: 1080)
        try await withMonitors([left, monitorInfo(name: "Right", x: 1920, width: 2560, height: 1440)]) {
            let monitors = Monitor.all.map(ObjectIdentifier.init).toSet()
            let newRight = monitorInfo(name: "Right", x: 1920, width: 1280, height: 720)
            try await withMonitors([left, newRight]) {
                assertEquals(Monitor.all.map(ObjectIdentifier.init).toSet(), monitors)
                assertEquals(left.toMonitorOrRearrangeMonitors().info.width, 1920)
                assertEquals(newRight.toMonitorOrRearrangeMonitors().info.width, 1280)
            }
        }
    }

    @Test func testNothingChanged() {
        let monitor = mainMonitorInfo.toMonitorOrRearrangeMonitors()
        let workspace = globalFocus.workspace
        gcMonitors()
        #expect(mainMonitorInfo.toMonitorOrRearrangeMonitors() === monitor)
        #expect(Monitor.all.singleOrNil() === monitor)
        #expect(mainMonitorInfo.visibleWorkspace === workspace)
    }
}

@MainActor
private func withMonitors(_ monitors: [MonitorInfoImpl], _ body: @MainActor () async throws -> Void) async throws {
    defer { gcMonitors() } // Don't leak the monitor configuration to other tests
    try await $testMonitorInfos.withValue(monitors) {
        gcMonitors()
        try await body()
    }
}

private func monitorInfo(name: String, x: CGFloat = 0, width: CGFloat, height: CGFloat, menuBarHeight: CGFloat = 0) -> MonitorInfoImpl {
    MonitorInfoImpl(
        monitorAppKitNsScreenScreensId: 1,
        name: name,
        rect: Rect(topLeftX: x, topLeftY: 0, width: width, height: height),
        visibleRect: Rect(topLeftX: x, topLeftY: menuBarHeight, width: width, height: height - menuBarHeight),
        isMain: x == 0,
    )
}
