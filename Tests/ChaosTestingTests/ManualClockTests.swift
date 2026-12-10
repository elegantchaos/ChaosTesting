// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 10/12/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import ChaosTesting
import Testing

/// Checks that a manual clock wakes sleepers only when advanced, and honours cancellation.
struct ManualClockTests {
  /// A sleeper wakes once the clock reaches its deadline, and not before.
  @Test(.timeLimit(.minutes(1)))
  func wakesSleepersAtTheirDeadline() async throws {
    let clock = ManualClock()
    let woken = TestGate()
    let sleeper = Task {
      try await clock.sleep(for: .seconds(5))
      await woken.pass()
    }
    await clock.sleepers()

    clock.advance(by: .seconds(4))
    #expect(woken.arrivalCount == 0)
    clock.advance(by: .seconds(1))

    await woken.arrivals()
    woken.open()
    try await sleeper.value
    #expect(clock.deadlines == [.seconds(5)])
  }

  /// A deadline that has already passed returns at once.
  @Test(.timeLimit(.minutes(1)))
  func pastDeadlinesReturnAtOnce() async throws {
    let clock = ManualClock()
    clock.advance(by: .seconds(10))

    try await clock.sleep(until: ManualClock.Instant(offset: .seconds(5)), tolerance: nil)

    #expect(clock.deadlines == [.seconds(5)])
  }

  /// Cancelling a sleeper throws `CancellationError` without the clock moving.
  @Test(.timeLimit(.minutes(1)))
  func cancellationWakesASleeper() async {
    let clock = ManualClock()
    let sleeper = Task { try await clock.sleep(for: .seconds(5)) }
    await clock.sleepers()

    sleeper.cancel()

    await #expect(throws: CancellationError.self) { try await sleeper.value }
  }

  /// Cancelling a wait for sleepers ends it, though nothing is sleeping.
  @Test(.timeLimit(.minutes(1)))
  func cancellationEndsAWaitForSleepers() async {
    let clock = ManualClock()
    let watcher = Task { await clock.sleepers() }

    watcher.cancel()
    await watcher.value

    #expect(clock.deadlines.isEmpty)
  }
}
