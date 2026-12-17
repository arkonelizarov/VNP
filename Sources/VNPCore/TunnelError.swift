import Foundation

public struct TunnelError: LocalizedError, Equatable {
    public let errorDescription: String?
    public init(_ text: String) { errorDescription = text }
}
