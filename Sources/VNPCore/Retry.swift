import Foundation

/// Tries something again while it is still needed, with longer and longer pauses.
@MainActor
public enum Retry {
    /// About a minute in all.
    public static let pauses: [Duration] = [1, 2, 4, 8, 15, 30].map { .seconds($0) }

    /// Returns whether it is still needed a moment after the last try, so that someone can be told.
    public static func run(pauses: [Duration] = pauses, moment: Duration = .seconds(5), isNeeded: () -> Bool, action: () -> Void) async -> Bool {
        for pause in [.zero] + pauses {
            try? await Task.sleep(for: pause)
            guard !Task.isCancelled else { return false }
            if isNeeded() { action() }
        }
        try? await Task.sleep(for: moment)
        return !Task.isCancelled && isNeeded()
    }
}
