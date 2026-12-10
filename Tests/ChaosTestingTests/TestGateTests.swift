// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 10/12/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import ChaosTesting
import Testing

/// Checks that a gate holds work until opened, reports arrivals, and lets cancellation through.
struct TestGateTests {
  /// Work held at the gate finishes only after the gate opens.
  @Test(.timeLimit(.minutes(1)))
  func holdsWorkUntilOpened() async {
    let gate = TestGate()
    let finished = TestGate()
    let work = Task {
      await gate.pass()
      await finished.pass()
    }

    await gate.arrivals()
    #expect(finished.arrivalCount == 0)

    gate.open()
    await finished.arrivals()
    finished.open()
    await work.value
    #expect(gate.arrivalCount == 1)
  }

  /// Work arriving after the gate opens goes straight through.
  @Test(.timeLimit(.minutes(1)))
  func openGateLetsWorkThrough() async {
    let gate = TestGate()
    gate.open()

    await gate.pass()

    #expect(gate.isOpen)
    #expect(gate.arrivalCount == 1)
  }

  /// A wait for several arrivals ends only when they have all arrived.
  @Test(.timeLimit(.minutes(1)))
  func waitsForEveryArrival() async {
    let gate = TestGate()
    let first = Task { await gate.pass() }
    await gate.arrivals(1)
    let second = Task { await gate.pass() }

    await gate.arrivals(2)

    #expect(gate.arrivalCount == 2)
    gate.open()
    await first.value
    await second.value
  }

  /// Cancelling work held at the gate releases it, though the gate stays closed.
  @Test(.timeLimit(.minutes(1)))
  func cancellationReleasesHeldWork() async {
    let gate = TestGate()
    let work = Task {
      await gate.pass()
      return Task.isCancelled
    }
    await gate.arrivals()

    work.cancel()

    #expect(await work.value)
    #expect(gate.isOpen == false)
  }

  /// Cancelling a wait for arrivals ends it, though nothing arrived.
  @Test(.timeLimit(.minutes(1)))
  func cancellationEndsAWaitForArrivals() async {
    let gate = TestGate()
    let watcher = Task { await gate.arrivals() }

    watcher.cancel()
    await watcher.value

    #expect(gate.arrivalCount == 0)
  }
}
