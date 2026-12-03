import Foundation
import Testing
@testable import PVLogging

@Suite struct HistoryTests {
    private final class Listener: NSObject, PVLoggingEventProtocol {
        var observed: [String] = []
        func updateHistory(sender: PVLogging) {
            observed.append(sender.history.first!.text)
            sender.remove(listener: self)
        }
    }

    @Test func boundedHistoryAndReentrantListenerRemoval() {
        let logger = PVLogging()
        let listener = Listener()
        logger.register(listener: listener)
        for i in 0...1024 { logger.add(PVLogEntry(message: String(i))) }
        #expect(listener.observed == ["0"])
        #expect(logger.history.map(\.text) == (1...1024).reversed().map(String.init))
    }

    @Test func concurrentEntryIdentifiersAreUnique() {
        let ids = LockedState<Set<UInt>>([])
        DispatchQueue.concurrentPerform(iterations: 256) { _ in
            let index = PVLogEntry(message: "entry").entryIndex
            _ = ids.withLock { $0.insert(index) }
        }
        #expect(ids.withLock { $0.count } == 256)
    }
}
