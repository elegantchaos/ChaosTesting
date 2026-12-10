// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 18/11/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import Synchronization

/// A clock whose time moves only when a test advances it, for testing time-driven work, such as
/// retries or debouncing, without sleeping.
///
/// Inject it where the code under test takes a `Clock`. Sleepers suspend until the test
/// advances the clock past their deadline, or until their task is cancelled. A test awaits
/// `sleepers(_:)` to know the code has started waiting before it advances the clock. The
/// clock records each deadline a sleeper asked for, as a duration from its start, so tests can
/// check how long the code chose to wait.
public final class ManualClock: Clock, Sendable {
  /// The continuation of a task waiting for sleepers.
  private typealias Watcher = (count: Int, continuation: CheckedContinuation<Void, Never>)

  /// The clock's time, sleepers, deadlines and watchers.
  private let state = Mutex(State())

  /// Creates a clock at its start.
  public init() {}

  /// The current time.
  public var now: Instant { state.withLock { $0.now } }

  /// The clock measures time exactly.
  public var minimumResolution: Duration { .zero }

  /// The deadlines sleepers have asked for, in order, as durations from the clock's start.
  public var deadlines: [Duration] { state.withLock { $0.deadlines } }

  /// Suspends until the clock reaches `deadline`, or throws `CancellationError` if the task is
  /// cancelled first.
  public func sleep(until deadline: Instant, tolerance _: Duration?) async throws {
    let id = state.withLock { state in
      state.deadlines.append(deadline.offset)
      return deadline <= state.now ? nil : state.makeID()
    }
    guard let id else { return }
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (continuation: Sleeper.Continuation) in
        let (cancelled, watchers) = state.withLock { state in
          if state.cancelled.remove(id) != nil { return (true, [Watcher]()) }
          state.sleepers.append(Sleeper(id: id, deadline: deadline, continuation: continuation))
          return (false, state.takeWatchers())
        }
        for watcher in watchers { watcher.continuation.resume() }
        if cancelled { continuation.resume(throwing: CancellationError()) }
      }
    } onCancel: {
      let sleeper = state.withLock { state in
        if let index = state.sleepers.firstIndex(where: { $0.id == id }) {
          return Optional(state.sleepers.remove(at: index))
        }
        state.cancelled.insert(id)
        return nil
      }
      sleeper?.continuation.resume(throwing: CancellationError())
    }
  }

  /// Moves the clock on by `duration`, waking every sleeper whose deadline it reaches.
  public func advance(by duration: Duration) {
    let woken = state.withLock { state in
      state.now = state.now.advanced(by: duration)
      let now = state.now
      let woken = state.sleepers.filter { $0.deadline <= now }
      state.sleepers.removeAll { $0.deadline <= now }
      return woken
    }
    for sleeper in woken { sleeper.continuation.resume() }
  }

  /// Suspends until at least `count` sleepers are suspended on the clock, or the task is
  /// cancelled.
  public func sleepers(_ count: Int = 1) async {
    let id = state.withLock { state in state.sleepers.count >= count ? nil : state.makeID() }
    guard let id else { return }
    await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        let resumeNow = state.withLock { state in
          if state.cancelled.remove(id) != nil || state.sleepers.count >= count { return true }
          state.watchers[id] = (count, continuation)
          return false
        }
        if resumeNow { continuation.resume() }
      }
    } onCancel: {
      let watcher = state.withLock { state in
        if let watcher = state.watchers.removeValue(forKey: id) { return Optional(watcher) }
        state.cancelled.insert(id)
        return nil
      }
      watcher?.continuation.resume()
    }
  }
}

extension ManualClock {
  /// A moment on a manual clock, as a duration from its start.
  public struct Instant: InstantProtocol {
    /// The time since the clock started.
    public var offset: Duration

    /// Creates the instant `offset` after the clock's start.
    public init(offset: Duration) {
      self.offset = offset
    }

    /// The instant `duration` after this one.
    public func advanced(by duration: Duration) -> Instant { Instant(offset: offset + duration) }

    /// The time from this instant to `other`.
    public func duration(to other: Instant) -> Duration { other.offset - offset }

    /// Orders instants by their offset.
    public static func < (lhs: Instant, rhs: Instant) -> Bool { lhs.offset < rhs.offset }
  }

  /// A task suspended until the clock reaches its deadline.
  private struct Sleeper {
    /// The continuation that resumes a sleeper.
    typealias Continuation = CheckedContinuation<Void, any Error>

    /// Identifies the sleeper, so cancellation can find it.
    let id: Int

    /// When the sleeper wakes.
    let deadline: Instant

    /// Resumes the sleeper.
    let continuation: Continuation
  }

  /// Everything the clock tracks, guarded together.
  private struct State {
    /// The current time.
    var now = Instant(offset: .zero)

    /// The suspended sleepers.
    var sleepers: [Sleeper] = []

    /// Every deadline asked for, in order.
    var deadlines: [Duration] = []

    /// Tasks waiting for a number of sleepers.
    var watchers: [Int: Watcher] = [:]

    /// Tasks cancelled before they could suspend.
    var cancelled: Set<Int> = []

    /// The last identifier handed out.
    var lastID = 0

    /// Returns a new identifier.
    mutating func makeID() -> Int {
      lastID += 1
      return lastID
    }

    /// Removes and returns the watchers the current sleepers satisfy.
    mutating func takeWatchers() -> [Watcher] {
      let ready = watchers.filter { $0.value.count <= sleepers.count }
      for key in ready.keys { watchers[key] = nil }
      return Array(ready.values)
    }
  }
}
