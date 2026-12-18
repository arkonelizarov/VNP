import Foundation

/// How macOS opens the app at login. `SMAppService` in the app, something made up in the tests.
@MainActor
public protocol LoginService {
    var isOn: Bool { get }
    /// The user turned the app off in System Settings, and only they can turn it on again.
    var isBlocked: Bool { get }
    func register() throws
    func unregister() throws
}

/// Auto-launch is on after the first start. From then on macOS keeps the choice, wherever it was
/// made: in VNP or in System Settings.
@MainActor
public struct LoginItem {
    private let service: any LoginService
    private let defaults: UserDefaults
    private let key = "autoLaunchSet"

    public init(service: any LoginService, defaults: UserDefaults = .standard) {
        self.service = service
        self.defaults = defaults
    }

    public var isOn: Bool { service.isOn }

    /// Turns auto-launch on once, unless it was already turned off in VNP 0.4 or System Settings.
    public func start() throws {
        guard !defaults.bool(forKey: key) else { return }
        let wasTurnedOff = defaults.object(forKey: "autoLaunch") as? Bool == false
        if !wasTurnedOff, !service.isOn, !service.isBlocked { try service.register() }
        defaults.set(true, forKey: key)
    }

    /// False when only System Settings can turn it on.
    public func set(_ isOn: Bool) throws -> Bool {
        if isOn, !service.isOn {
            if service.isBlocked { return false }
            try service.register()
        } else if !isOn, service.isOn {
            try service.unregister()
        }
        return true
    }
}
