// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 10/12/2026.
//  Copyright © 2026 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import ChaosTesting
import Observation
import Testing

/// Checks that observed changes are reported only for what was read.
@MainActor
struct ObservedChangeTests {
  /// Changing a property that was read reports a change.
  @Test
  func changesToWhatWasReadAreReported() {
    let model = Model()
    let change = observeChange { _ = model.read }

    model.read += 1

    #expect(change.happened)
  }

  /// Changing a property that was not read reports nothing.
  @Test
  func changesToAnythingElseAreIgnored() {
    let model = Model()
    let change = observeChange { _ = model.read }

    model.unread += 1

    #expect(change.happened == false)
  }
}

/// Observable state with one property the tests read and one they leave alone.
@MainActor
@Observable
private final class Model {
  /// The property the observation reads.
  var read = 0

  /// The property the observation does not read.
  var unread = 0
}
