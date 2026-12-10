// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 15/10/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import Observation
import Synchronization
import Testing

/// Suspends until `condition` holds, re-checking it whenever something it reads changes, and
/// returns whether it held.
///
/// The condition is evaluated under observation tracking, so it must read the `@Observable`
/// state whose changes can make it true; a change to anything else does not wake the wait.
///
/// The wait is bounded so that missing progress fails the test instead of hanging it. If the
/// condition still does not hold after `limit`, or the task is cancelled first, the wait
/// records an issue at the caller's line and returns `false`. The limit is a failure bound,
/// not a delay: a wait whose condition comes true returns as soon as it does.
@MainActor
@discardableResult
public func waitUntil(
  within limit: Duration = .seconds(10),
  sourceLocation: SourceLocation = #_sourceLocation,
  _ condition: @escaping @MainActor () -> Bool
) async -> Bool {
  let signal = WaitSignal()
  let timer = Task {
    guard (try? await Task.sleep(for: limit)) != nil else { return }
    signal.end(.expired)
  }
  defer { timer.cancel() }

  let ending = await withTaskCancellationHandler {
    while true {
      if condition() { return WaitSignal.Ending?.none }
      if let ending = signal.ending { return ending }
      await withCheckedContinuation { continuation in
        signal.park(continuation)
        withObservationTracking {
          _ = condition()
        } onChange: {
          signal.wake()
        }
      }
    }
  } onCancel: {
    signal.end(.cancelled)
  }

  switch ending {
  case nil:
    return true
  case .expired:
    Issue.record("The condition did not hold within \(limit).", sourceLocation: sourceLocation)
  case .cancelled:
    Issue.record(
      "The task was cancelled before the condition held.", sourceLocation: sourceLocation)
  }
  return false
}

/// Wakes a parked wait when something it watches changes, or when the wait ends.
///
/// A wake-up that arrives before the wait parks is kept, so the next park resumes at once
/// and the wait re-checks its condition instead of missing the change.
private final class WaitSignal: Sendable {
  /// The parked continuation, any wake-up not yet delivered, and how the wait ended.
  private let state = Mutex(State())

  /// How the wait ended, or `nil` while it is still going.
  var ending: Ending? { state.withLock { $0.ending } }

  /// Parks `continuation`, or resumes it at once if a wake-up is waiting.
  func park(_ continuation: CheckedContinuation<Void, Never>) {
    let resumeNow = state.withLock { state in
      guard !state.isWoken else {
        state.isWoken = false
        return true
      }
      state.parked = continuation
      return false
    }
    if resumeNow { continuation.resume() }
  }

  /// Resumes the parked continuation, or keeps the wake-up for the next park.
  func wake() {
    let parked = state.withLock { state in
      guard let parked = state.parked else {
        state.isWoken = true
        return CheckedContinuation<Void, Never>?.none
      }
      state.parked = nil
      return parked
    }
    parked?.resume()
  }

  /// Ends the wait for `reason`, unless it has already ended, and wakes it.
  func end(_ reason: Ending) {
    state.withLock { state in
      if state.ending == nil { state.ending = reason }
    }
    wake()
  }

  /// Why a wait ended without its condition holding.
  enum Ending: Sendable {
    /// The time limit passed.
    case expired

    /// The waiting task was cancelled.
    case cancelled
  }

  /// Everything the signal tracks, guarded together.
  private struct State {
    /// The continuation of the parked wait, if it is parked.
    var parked: CheckedContinuation<Void, Never>?

    /// Whether a wake-up arrived while nothing was parked.
    var isWoken = false

    /// How the wait ended, or `nil` while it is still going.
    var ending: Ending?
  }
}
