import Foundation

/// Finds the addresses of servers given by name.
///
/// macOS blocks name lookups too while a server that carries all traffic is connecting, and such a
/// lookup hangs for half a minute. So nobody waits for one longer than asked.
public enum ServerLookup {
    private final class Answers: @unchecked Sendable {
        private let lock = NSLock()
        private var found: [String: String] = [:]
        func add(_ address: String, for host: String) { lock.withLock { found[host] = address } }
        var all: [String: String] { lock.withLock { found } }
    }

    /// Replies once, with whatever was found in time.
    public static func find(_ hosts: [String], within seconds: Double, reply: @escaping @Sendable ([String: String]) -> Void) {
        let answers = Answers(), group = DispatchGroup()
        for host in hosts {
            group.enter()
            Thread.detachNewThread {
                if let address = address(of: host) { answers.add(address, for: host) }
                group.leave()
            }
        }
        Thread.detachNewThread {
            _ = group.wait(timeout: .now() + seconds)
            reply(answers.all)
        }
    }

    /// Finds nothing as soon as the task is cancelled.
    public static func find(_ hosts: [String], within seconds: Double) async -> [String: String] {
        let (answers, continuation) = AsyncStream<[String: String]>.makeStream()
        find(hosts, within: seconds) { continuation.yield($0); continuation.finish() }
        for await found in answers { return found }
        return [:]
    }

    /// IPv4 first, like WireGuard's own lookup.
    private static func address(of host: String) -> String? {
        var hints = addrinfo(), list: UnsafeMutablePointer<addrinfo>?
        hints.ai_flags = AI_ALL
        hints.ai_socktype = SOCK_DGRAM
        guard getaddrinfo(host, nil, &hints, &list) == 0 else { return nil }
        defer { freeaddrinfo(list) }
        let all = sequence(first: list, next: { $0?.pointee.ai_next }).compactMap { $0?.pointee }
        guard let best = all.first(where: { $0.ai_family == AF_INET }) ?? all.first(where: { $0.ai_family == AF_INET6 }) else { return nil }
        var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        guard getnameinfo(best.ai_addr, best.ai_addrlen, &text, socklen_t(text.count), nil, 0, NI_NUMERICHOST) == 0 else { return nil }
        return String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
