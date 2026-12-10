// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 10/12/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import Synchronization

/// Holds work at a known point until the test lets it through.
///
/// A test fake calls `pass()` where the work should stop, such as at the start of a fetch. The
/// test awaits `arrivals(_:)` to know that the work has reached that point, checks or cancels
/// it while it is held, then calls `open()` to let it, and everything after it, carry on.
///
/// Work held at the gate is released when its task is cancelled, so a fake that honours
/// cancellation can be tested by cancelling it at the gate. A wait for arrivals also ends when
/// its task is cancelled, so a test time limit can stop it.
public final class TestGate: Sendable {
  /// The continuation of a task suspended at the gate or waiting for arrivals.
  private typealias Continuation = CheckedContinuation<Void, Never>

  /// The gate's state, waiting work and arrival watchers.
  private let state = Mutex(State())

  /// Creates a closed gate.
  public init() {}

  /// Whether the gate has been opened.
  public var isOpen: Bool { state.withLock { $0.isOpen } }

  /// How many times work has reached the gate.
  public var arrivalCount: Int { state.withLock { $0.arrivals } }

  /// Records an arrival, then suspends until the gate opens or the task is cancelled.
  public func pass() async {
    let (id, watchers) = state.withLock { state in
      state.arrivals += 1
      let ready = state.watchers.filter { $0.value.count <= state.arrivals }
      for key in ready.keys { state.watchers[key] = nil }
      return (state.isOpen ? nil : state.makeID(), ready.values.map(\.continuation))
    }
    for watcher in watchers { watcher.resume() }
    guard let id else { return }
    await suspend(id) { state, continuation in
      guard !state.isOpen else { return true }
      state.passing[id] = continuation
      return false
    }
  }

  /// Suspends until work has reached the gate `count` times in all, or the task is cancelled.
  public func arrivals(_ count: Int = 1) async {
    let id = state.withLock { state in state.arrivals >= count ? nil : state.makeID() }
    guard let id else { return }
    await suspend(id) { state, continuation in
      guard state.arrivals < count else { return true }
      state.watchers[id] = Watcher(count: count, continuation: continuation)
      return false
    }
  }

  /// Opens the gate, releasing the work held at it and letting later arrivals straight through.
  public func open() {
    let released = state.withLock { state in
      state.isOpen = true
      defer { state.passing.removeAll() }
      return Array(state.passing.values)
    }
    for continuation in released { continuation.resume() }
  }

  /// Suspends as `id` until resumed or cancelled.
  ///
  /// `register` runs under the lock and either stores the continuation, returning `false`, or
  /// returns `true` to resume at once because the awaited state has already arrived.
  private func suspend(
    _ id: Int, register: @Sendable (inout State, Continuation) -> Bool
  ) async {
    await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        let resumeNow = state.withLock { state in
          state.cancelled.remove(id) != nil || register(&state, continuation)
        }
        if resumeNow { continuation.resume() }
      }
    } onCancel: {
      let continuation = state.withLock { state in
        if let continuation = state.passing.removeValue(forKey: id)
          ?? state.watchers.removeValue(forKey: id)?.continuation
        {
          return Optional(continuation)
        }
        state.cancelled.insert(id)
        return nil
      }
      continuation?.resume()
    }
  }
}

extension TestGate {
  /// A wait for a number of arrivals.
  private struct Watcher {
    /// The arrival count that ends the wait.
    let count: Int

    /// Resumes the waiting task.
    let continuation: Continuation
  }

  /// Everything the gate tracks, guarded together.
  private struct State {
    /// Whether the gate is open.
    var isOpen = false

    /// How many times work has reached the gate.
    var arrivals = 0

    /// The next identifier to hand out.
    var nextID = 0

    /// Work held at the gate.
    var passing: [Int: Continuation] = [:]

    /// Waits for arrivals.
    var watchers: [Int: Watcher] = [:]

    /// Tasks cancelled before they could suspend.
    var cancelled: Set<Int> = []

    /// Returns a new identifier.
    mutating func makeID() -> Int {
      nextID += 1
      return nextID
    }
  }
}
