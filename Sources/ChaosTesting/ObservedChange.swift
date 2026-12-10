// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 10/12/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import Observation
import Synchronization

/// Records whether observation reported a change to what `read` reads.
///
/// `read` runs at once under observation tracking. The returned flag turns on at the first
/// change to any `@Observable` property it read, and stays on. Use it to check that an update
/// notifies observers, or that it leaves what a view would render alone.
public func observeChange(_ read: () -> Void) -> ObservedChange {
  let change = ObservedChange()
  withObservationTracking(read) {
    change.fire()
  }
  return change
}

/// Whether observation has reported a change, as returned by `observeChange(_:)`.
public final class ObservedChange: Sendable {
  /// Whether the change has been reported.
  private let state = Mutex(false)

  /// Whether a change has been reported.
  public var happened: Bool { state.withLock { $0 } }

  /// Records that the change was reported.
  fileprivate func fire() { state.withLock { $0 = true } }
}
