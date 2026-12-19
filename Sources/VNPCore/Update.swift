import Foundation

public enum Update {
    /// Installs once VNP is not in use, or not at all if auto-update is turned off meanwhile.
    @MainActor
    public static func whenUnused(isEnabled: @MainActor () -> Bool, mayRestart: @MainActor () -> Bool, pause: Duration = .seconds(1),
                                  check: @MainActor () async throws -> Void, install: @MainActor () throws -> Void) async throws {
        while isEnabled() {
            if mayRestart() {
                // Once more, because the wait may have been long: what is installed must be what was checked.
                try await check()
                // That took a moment too, and someone may have opened the window or turned auto-update off.
                if isEnabled(), mayRestart() { return try install() }
            }
            try await Task.sleep(for: pause)
        }
    }

    /// Swaps the app in one step. If that fails, the installed copy stays as it was.
    public static func replace(_ installed: URL, with app: URL) throws {
        _ = try FileManager.default.replaceItemAt(installed, withItemAt: app)
    }
}
