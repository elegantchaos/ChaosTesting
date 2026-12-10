# Bounded Waits, Gates and Clocks (2.0.0)

A Bookish lifecycle test whose wiring was removed hung for eighteen hours instead of failing.
`waitUntil` parked on a continuation that only an observed change could resume, so when the test's
time limit cancelled it, nothing woke it. Its documentation said to pair it with `.timeLimit`,
and that pairing never worked.

## Changed

- `waitUntil` is bounded. It takes `within:` (ten seconds by default) and the caller's source
  location, and returns whether the condition held. When the limit passes or the task is
  cancelled, it records an issue at the caller's line and returns `false`. A condition that comes
  true still returns at once, so the bound only decides how quickly a stall fails. Existing calls
  compile unchanged.
- The `Test` extensions are gone. `bundleURL`, `buildFolderURL`, `urlForTool` and `inTempFolder`
  never used the test, so callers wrote `Test.current?.…`, and when `Test.current` was nil, as in
  a detached task, the optional chain skipped the work and the test passed having done nothing.
  They are now `TestBundle.url`, `TestBundle.buildFolder`, `TestBundle.tool(named:)` and
  `TestScratchDirectory.withDirectory(_:)`.

## Added

- `TestGate`: holds work at a known point until the test opens it, with `arrivals(_:)` as the
  signal that work reached the gate. Bookish had three hand-rolled versions.
- `ManualClock`: a `Clock` that moves only when advanced, from Bookish's lookup tests. Its
  `sleepers(_:)` wait now suspends on a signal instead of yielding in a loop.
- `observeChange(_:)`: records whether observation reported a change to what a closure read,
  from Bookish's datastore UI tests.

## Platforms

The floor rises to macOS 15, iOS 18, tvOS 18 and watchOS 11 for `Mutex`. Every current consumer
is above it. Removing the `Test` extensions and raising the floor make this 2.0.0.

## Lessons

- Every continuation a test helper parks needs a cancellation path. A test's time limit works
  only through cancellation, and it never reaches an unstructured `Task` the test awaits; two of
  the new tests hung on exactly that until fixed.
