// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 15/10/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import ChaosTesting
import Observation
import Testing

/// Checks that waiting on observable state returns once the condition holds, and fails the
/// test instead of hanging when it never does.
@MainActor
struct WaitUntilTests {
  /// A condition that already holds returns at once.
  @Test(.timeLimit(.minutes(1)))
  func returnsAtOnceWhenTheConditionHolds() async {
    let counter = Counter()
    counter.value = 1

    let held = await waitUntil { counter.value == 1 }

    #expect(held)
  }

  /// A condition made true by a later change returns after that change.
  @Test(.timeLimit(.minutes(1)))
  func returnsAfterTheObservedValueChanges() async {
    let counter = Counter()
    Task { @MainActor in
      for _ in 0..<3 { counter.value += 1 }
    }

    let held = await waitUntil { counter.value == 3 }

    #expect(held)
    #expect(counter.value == 3)
  }

  /// A condition that never holds fails the test once the limit passes.
  @Test(.timeLimit(.minutes(1)))
  func failsWhenTheLimitPasses() async {
    let counter = Counter()

    await withKnownIssue {
      let held = await waitUntil(within: .milliseconds(50)) { counter.value == 1 }
      #expect(held == false)
    }
  }

  /// Cancelling a task before it starts waiting ends the wait at once, failing the test.
  @Test(.timeLimit(.minutes(1)))
  func failsWhenCancelledBeforeWaiting() async {
    let counter = Counter()

    await withKnownIssue {
      let wait = Task { @MainActor in
        await waitUntil { counter.value == 1 }
      }
      wait.cancel()

      #expect(await wait.value == false)
    }
  }

  /// Cancelling a task parked waiting for a change ends the wait, though nothing changes, and
  /// fails the test.
  @Test(.timeLimit(.minutes(1)))
  func failsWhenCancelledWhileWaiting() async {
    let counter = Counter()
    let (parked, signalParked) = AsyncStream.makeStream(of: Void.self)
    var checks = 0

    await withKnownIssue {
      let wait = Task { @MainActor in
        await waitUntil {
          checks += 1
          // The second check is the one made under observation, as the wait parks.
          if checks == 2 { signalParked.yield() }
          return counter.value == 1
        }
      }
      for await _ in parked { break }
      wait.cancel()

      #expect(await wait.value == false)
    }
  }
}

/// Observable state for the tests to wait on.
@MainActor
@Observable
private final class Counter {
  /// The value the tests change and wait on.
  var value = 0
}
