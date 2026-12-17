import Foundation
import SystemExtensions

/// Turns on VNP's network extension. macOS asks the user to allow it once; after that, and after
/// app updates, this finishes silently.
@MainActor
final class ExtensionInstaller: NSObject, OSSystemExtensionRequestDelegate {
    enum State: Equatable { case starting, needsApproval, ready, failed(String) }

    var onChange: (State) -> Void = { _ in }

    func activate(_ identifier: String) {
        let request = OSSystemExtensionRequest.activationRequest(forExtensionWithIdentifier: identifier, queue: .main)
        request.delegate = self
        OSSystemExtensionManager.shared.submitRequest(request)
    }

    nonisolated func request(_ request: OSSystemExtensionRequest, actionForReplacingExtension existing: OSSystemExtensionProperties,
                             withExtension ext: OSSystemExtensionProperties) -> OSSystemExtensionRequest.ReplacementAction { .replace }

    nonisolated func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) { report(.needsApproval) }

    nonisolated func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
        report(result == .completed ? .ready : .failed("Restart your Mac to finish updating VNP."))
    }

    nonisolated func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) {
        let isMisplaced = (error as? OSSystemExtensionError)?.code == .unsupportedParentBundleLocation
        report(.failed(isMisplaced ? "Move VNP to the Applications folder, then open it again."
                                   : "macOS did not start VNP's network extension: \(error.localizedDescription)"))
    }

    // The request's queue is the main queue.
    nonisolated private func report(_ state: State) { MainActor.assumeIsolated { onChange(state) } }
}
