# ChaosTesting

Some swift-test helpers.

## Scratch folders

`TestScratchDirectory.makeDirectory()` returns a new, empty folder for a test to write to:

```swift
let folder = try TestScratchDirectory.makeDirectory()
```

Tests do not need to remove these folders. Every folder a test process makes goes under
`<test bundle name>/<process id>` in the user's temporary directory. That process folder is
removed when the process exits, and folders left by processes that are no longer running, such
as crashed runs, are removed the next time a test process makes a folder.

`TestScratchDirectory.withDirectory { url in ... }` makes its folder the same way, and also
removes it as soon as the closure returns or throws.

## Settings

`TestSettings()` is a `UserDefaults` subclass that keeps its values in memory, so a test can
pass it anywhere a `UserDefaults` is expected without touching the user's preferences or leaving
a preferences file behind. `TestSettings.persistentSuite(prefix:)` makes a real suite with a
recognisable name, for the rare test that needs the preferences system itself.

## Waiting for observable state

`await waitUntil { model.isReady }` suspends until the condition holds, re-checking it whenever
the `@Observable` state it reads changes, and returns whether it held. The wait is bounded: if
the condition still does not hold after `within:` (ten seconds by default), or the task is
cancelled, it records an issue at the caller's line and returns `false`, so missing progress
fails the test instead of hanging it. A condition that comes true returns at once.

`observeChange { _ = model.title }` reads under observation tracking and returns a flag that
turns on when anything it read changes, for checking that an update notifies observers, or
leaves alone what a view renders.

## Holding work at a known point

`TestGate` lets a test stop work at a chosen point. A fake calls `await gate.pass()` where the
work should stop; the test awaits `gate.arrivals()` to know it got there, checks or cancels it,
then calls `gate.open()` to let it carry on. Cancelling held work releases it.

## Controlling time

`ManualClock` is a `Clock` whose time moves only when the test calls `advance(by:)`. Inject it
where the code under test takes a clock, await `clock.sleepers()` to know the code is waiting,
then advance past its deadline. `deadlines` records how long each sleeper asked to wait.

## Test bundle and tools

`TestBundle.url` and `TestBundle.buildFolder` locate the running test bundle and the build
folder that holds it. `TestBundle.tool(named:)` finds a tool built alongside the tests, falling
back to the system `PATH`.
