import AppKit
import Common
import os

/// Audit trail of everything that can move the focus or make a window disappear from the screen.
/// The messages have 'notice' level, so macOS persists them, and they can be examined after the fact:
///
///     /usr/bin/log show --last 1h --style compact --predicate 'subsystem == "bobko.aerospace" && category == "focus"'
///
/// Window titles are deliberately not logged because they may contain sensitive data
private let focusLogger = Logger(subsystem: aeroSpaceAppId, category: "focus")

func logFocus(_ message: @autoclosure () -> String) {
    if isUnitTest { return }
    let message = message()
    let cause = refreshSessionEvent.map { " [cause: \($0)]" } ?? ""
    focusLogger.notice("\(message, privacy: .public)\(cause, privacy: .public)")
}

/// Helps to distinguish user initiated app switches (click, cmd-tab) from apps that activate themselves
func lastUserInputForLog() -> String {
    func ago(_ type: CGEventType) -> String {
        let seconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
        return "\((seconds * 100).rounded() / 100)s"
    }
    return "last input: click \(ago(.leftMouseDown)) ago, key \(ago(.keyDown)) ago, modifier \(ago(.flagsChanged)) ago"
}

extension Window {
    var idForLog: String { "window \(windowId) (\(app.name ?? "?"), \(app.rawAppBundleId ?? "no bundle id"), PID: \(app.pid))" }
}

extension LiveFocus {
    var idForLog: String { "\(windowOrNil?.idForLog ?? "no window") on workspace \(workspace.name)" }
}
