import Foundation

/// Tries something again while it is still needed, with longer and longer pauses.
@MainActor
public enum Retry {
    /// About a minute in all.
    public static let pauses: [Duration] = [1, 2, 4, 8, 15, 30].map { .seconds($0) }

    public static func run(pauses: [Duration] = pauses, isNeeded: () -> Bool, action: () -> Void) async {
        for pause in [.zero] + pauses {
            try? await Task.sleep(for: pause)
            guard !Task.isCancelled else { return }
            if isNeeded() { action() }
        }
    }
}
