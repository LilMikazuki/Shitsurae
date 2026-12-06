# Working in this repository

## Commands

```bash
swift test --package-path ShitsuraeCore     # the whole logic suite
swiftformat --lint .                        # must be clean before committing
xcodegen generate                           # after adding or moving a file
xcodebuild -project Shitsurae.xcodeproj -scheme Shitsurae -configuration Debug build
```

Builds sign with team `ZDYSZRY898`; without that certificate, append
`CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=`, and Focus binding will not work in that build.

`Shitsurae.xcodeproj` is generated and git-ignored. Adding a source file means
regenerating it; `project.yml` is the source of truth.

## Layering

`Shitsurae` (app) → `ShitsuraeKit` (layouts, services, `AppModel`) →
`ShitsuraeCore` (the Dock domain). The arrows never point the other way.
`ShitsuraeCore` must not learn what a layout is, and `ShitsuraeKit` must not
import SwiftUI.

## Conventions

- **Do not write comments.** Names and types carry the meaning, and a comment
  restating the code goes stale at the next edit. Tests included.
- The one exception is a reader who would otherwise delete or "simplify"
  something load-bearing and bring the bug back. Then say why it is
  load-bearing, in two or three lines: the `nil` clear in `DockWriter.set` and
  the `onKeyUp` append in `HotkeyService` are the shape of it.
  Never a paragraph, and never a comment about what the code does.
- Everything in the repository is in English: identifiers, comments, commit
  messages, CI step names.
- A log line records an outcome and its identifiers; it is not a comment. A line
  that would only restate the next statement is not written.
- A failure is logged once, at the site that decides its outcome. A throw site
  logs only a fact the error does not carry.
- Layout names never reach the log. Everything else that does is public, marked
  in one place — `SystemEventLog.record` — so a call site passes a plain `String`.
- Tests are named as sentences describing the guarantee
  (`aRestartFailureDoesNotSetTheActiveMark`), not after the method under test.
- A test that cannot fail is worse than no test. When adding one for a bug, check
  it actually fails against the unfixed code before committing.
- Pin the guarantee, not the edit. A test written against the line you just
  changed passes by construction and catches nothing later: state the rule in the
  user's terms ("a failure that already changed the Dock must not deny it"), not
  in the implementation's ("importFailed maps to writtenButNotApplied").

## Before changing anything on the Dock path

`DockEngine.apply` writes the user's Dock, and every blocker found late in
review lived there. Two rules, both mechanically enforced by
`DockFailureContractTests`:

- **Every error thrown after the domain is touched must map to a reason whose
  title and message admit it.** `DockFailureContractTests` builds its table from
  the errors rather than beside them. The domain state lives on the error itself
  (`DomainState.swift`), so a new case fails to compile in the sources until
  someone says whether the Dock has been written by then — before any test is
  even built. The table's sample list cannot be compiler-forced, because Swift
  cannot enumerate an enum with associated values; `theTableCoversEveryFailureOnTheDockPath`
  is the backstop for that half. A list that merely sits next to an exhaustive
  switch enforces neither, and fell two cases behind before this shape replaced it.
- **Redirecting an error to an existing reason means reading that reason's
  text.** The two are one edit, never two.

## What is deliberately left alone

- **`AppModel` is a facade over a genuinely coupled core, not a god object.**
  Every content edit has to run through `mutate`, which saves, replaces the
  layout in the list and clears the applied mark, so splitting the editor out
  would hand a new type the store, the marker and the list — most of the model's
  collaborators, for a thicker seam. The one content change that does not is
  `adoptDockPosition`; the invariants below say why.
  Eight review passes attributed no defect to its size.
- **The app target has no tests.** The logic that can be tested lives in the
  package; what remains in the views is layout and wiring. `TileDrag` and
  `LayoutNote` exist because the arithmetic and the wording belong where they
  can fail a test.
- **`ShitsuraeCore` imports AppKit, for `NSRunningApplication` in `DockRestarter`.** It is the
  only one-call API that asks the Dock to quit politely; Foundation's route to the same quit
  event is a hand-built `NSAppleEventDescriptor`. The package is macOS-only, and the link costs
  the CLI about 1.5 ms at launch. Injecting the process source would move three lines into Kit
  and the CLI, and the CLI would still link AppKit to supply them.
- **`DockEngine.applyIfNeeded` reads the domain twice.** The second read is `preview`'s own
  readability check, pinned by `previewFailsOnAnUnreadableDomain`; seeding the sandbox from raw
  values without it would turn a wrong-typed key into a clean preview. A warm read of the seven
  keys costs 0.005 ms. A second `preview` entry point on the Dock path is not worth that.

## Invariants worth knowing

- **`ShitsuraeFailure` has five cases, and exactly one of them —
  `writtenButNotApplied` — means the Dock has already changed.** Every other
  message promises the user that nothing was touched, so every error thrown
  after a write has to map to that one case. Pinned by
  `onlyWrittenButNotAppliedAdmitsTheDockChanged` and
  `everyReasonThrownAfterTheDomainIsWrittenAdmitsIt`. The case carries the
  `DockRestartError` behind it, which picks the wording: `killall Dock` finishes
  the job only when a running Dock refused to quit.
- **The user's way back is `Dock 1`, not a backup.** The seed captures the
  untouched Dock at first launch, and applying it restores every key the app can
  write, because a layout stores all seven and `nil` clears rather than skips.
  Its position follows the Dock like any applied layout's: moved while `Dock 1`
  was applied, the Dock comes back where it was moved, not where it first stood.
  Pinned by `applyingASavedStateAgainPutsBackEverySettingTheAppCanChange`.
- **A layout is shown from one file, and that file is the one `save` and
  `delete` address.** `<id>.json` wins over any other file holding the same id,
  so an edit is never shadowed by a stale copy; the losers are reported as
  duplicates and never deleted, except by Delete, which removes every file
  holding that layout, address last. A file under another name is renamed into
  place by `adoptStrayFiles()` at launch and on `refreshFromDisk()`. Pinned by
  `anEditIsNeverShadowedByAStaleCopyOfTheSameLayout` and
  `aSkippedDuplicateFileIsNamedNotHidden`.
- **A tile's identity is its path, not its bundle identifier.** Two applications
  may carry one identifier — Xcode and Xcode-beta, or two copies of Chrome — and
  the Dock holds both side by side. `DockLayout.withUniqueApps`,
  `AppModel.addApps` and the strip all key on `DockApp.id`, which is the path.
  Keying on the bundle id silently dropped the second tile. Pinned by
  `savingADockThatHoldsXcodeAndXcodeBetaKeepsBothTiles`.
- **The write and the restart are one step, in that order.** The Dock reads
  `persistent-apps` at launch and holds the tile list in memory, then writes it
  back enriched with its own `GUID` and bookmark data — which is why tiles in the
  domain carry keys `DockWriter` never emits. A write with no restart is not
  merely invisible: the running Dock overwrites it from memory, so the layout is
  lost rather than delayed. Nothing may be inserted between the write and
  `restarter.restart()` in `DockEngine.apply`.
- **A restart is not proof that the Dock took the write.** A Dock started from
  tiles the app wrote holds them unsaved for about four seconds, and asked to
  quit in that time it saves its own tiles over the write on the way out — tiles
  only, a setting written alongside survived. So `DockEngine` reads the domain
  back once the old Dock is gone and writes again, three times at most, before
  throwing `overwritten`. A Dock started from tiles it saved itself has nothing
  to save, which is why the second write holds. Tiles are compared by path: the
  Dock later rewrites labels in the system language. Measured on 2026-10-03;
  pinned by `aDockThatSavesItsOwnTilesOnTheWayOutDoesNotUndoTheApply` and
  `aLabelTheDockRewroteDoesNotCountAsItsOwnTiles`.
- **A Dock that has only just started cannot be asked to quit.** For its first
  50-100 ms `terminate()` answers `false`, the request is lost and the Dock
  stays. `DockRestarter` asks again until it is taken. A Dock that lived under a
  second comes back about a second later, not at once. Pinned by
  `aDockTooYoungToTakeTheRequestIsAskedAgainUntilItDoes`.
- **A layout that cannot be written to disk is not a Dock failure.** It raises
  `ShitsuraeAlertKind.saveFailed` — or `deleteFailed`, when the file could not
  be removed — whose text promises the Dock is untouched, which it is, because
  nothing reached `DockEngine`. Pinned by
  `aLayoutStoreFailureIsNotReportedAsADockFailure`.
- **Auto-Quit is a field of the layout, not Dock content.** `setQuitsOtherApps`
  saves the layout without going through `mutate`, so toggling it leaves the
  active mark alone: the Dock still holds that layout. Pinned by
  `turningAutoQuitOnKeepsTheActiveLayoutActive`.
- **The applied layout follows the Dock's position.** `DockPositionObserver`
  watches the `orientation` key, and `adoptDockPosition()` copies a changed
  position into the layout that carries the active mark — at launch too, for a
  move made while the app was not running. It saves without going through
  `mutate`: the Dock moved first and still holds the layout, so the mark stays.
  The app's own writes arrive while `isChangingDock` is up and are dropped;
  without that, every switch would hand the new layout's position to the one
  being left. With no mark, a move is recorded nowhere. Pinned by
  `aLayoutReturnedToAfterItsDockWasMovedDoesNotMoveTheDockBack`,
  `switchingLayoutsDoesNotRewriteTheLayoutBeingLeft` and
  `rememberingAMoveKeepsTheLayoutActiveAndDoesNotCountAsUsingIt`.
- **The settings window shows what `AppModel.page` says, and nothing else.**
  `.layout(id)` or `.general`, `nil` for neither; `selectedLayout` is derived
  from it. Saving moves the page, applying moves it only when a layout page is
  already shown, because applying is reachable from a global hotkey and an
  action outside the window must not move the window. A Focus apply never
  moves it: the user did not ask for it, and it would interrupt a rename or a
  hotkey recording. Pinned by
  `savingWhileGeneralIsShownShowsTheNewLayout`,
  `applyingWhileGeneralIsShownLeavesGeneralAlone`,
  `applyingWhileALayoutIsShownShowsTheAppliedOne` and
  `aFocusSwitchDoesNotMoveTheSettingsWindow`.
- **App Intents need a team signature.** On macOS 27 `linkd` rejects an app
  whose signature has no team (`Unable to get teamId … requiresValidatedBundle`):
  the Focus filter is listed in System Settings but cannot be opened, and nothing
  reaches the app. A build signed ad hoc therefore loses Focus binding silently,
  which is why `release.yml` refuses one. Measured on 2026-10-20 with a
  throwaway probe built like the app, signed both ways.
- **A Focus session returns to the layout from before it, unless the user took
  over.** The first Focus request that names a layout starts a session and keeps
  the layout carrying the mark as its return layout; switching to another bound
  Focus keeps it. "Nothing" — the Focus ended, or a Focus without a Shitsurae
  filter — ends the session: the return layout is applied without Auto-Quit and
  the apps Auto-Quit closed for the session are opened again if they are not
  running — unless a bound Focus is already waiting next, which carries the
  session on. A
  layout applied by hand ends the session without a return or a reopen, unless it
  is the session's own layout. A request equal to the last one handled is ignored, which
  is what keeps a manual choice from being undone at every launch and wake. The
  memory is persisted. Pinned by `aFocusThatEndsPutsBackTheLayoutAppliedBeforeIt`,
  `aLayoutAppliedByHandDuringAFocusStaysWhenTheFocusEnds`,
  `applyingTheFocusLayoutAgainByHandKeepsTheReturn`,
  `aLayoutChosenByHandSurvivesAWakeAndARelaunchWhileTheFocusStaysOn`,
  `appsAFocusQuitOpenAgainWhenItEnds` and
  `appsAFocusClosedAreNotOpenedUnderTheNextFocus`.
- **A Focus request waits for a Dock change in flight; a manual apply is still
  dropped.** A change in flight is a whole request, the reopen at a Focus's end
  included, so nothing runs between a return and its reopen. The latest waiting
  Focus request replaces an earlier one, takes the place in the queue of the
  latest arrival, and is handled against the session as it stands then. A
  Focus change the system delivers once must not be lost, while a dropped press
  is pressed again. Pinned by
  `aFocusChangeThatArrivesDuringARestartIsAppliedOnceTheRestartFinishes`,
  `ofSeveralFocusChangesDuringOneRestartOnlyTheLastTakesEffect` and
  `aLayoutPickedByHandDuringARestartIsStillDropped`.
- **A shortcut apply waits its turn and never raises an alert.** `applyForShortcut`
  joins the same queue a Focus request waits in, in arrival order, while a manual
  apply during a change is still dropped. It counts as a change by hand, so it ends
  a Focus session, and it never moves the settings page. Its failure goes back to
  Shortcuts as the existing reason's title and message, not to the alerts queue.
  Pinned by `aShortcutApplyDuringADockChangeWaitsAndThenApplies`,
  `aShortcutAndAFocusRequestThatWaitRunInTheOrderTheyArrived`,
  `aFocusThatTurnsOnBehindAWaitingShortcutIsNotUndoneByIt`,
  `aShortcutThatArrivesAsAFocusEndsIsNotUndoneByTheAppsTheFocusReopens`,
  `aFailedShortcutApplyRaisesNoAlert`, `aShortcutApplyEndsAFocusSession` and
  `aShortcutApplyDoesNotMoveTheSettingsWindow`.
- **One alert is on screen at a time, and the model decides which.** `alerts`
  is a queue, `alert` is its head, and `beginPresenting()` hands the head to
  one caller and `nil` to everyone after it until an answer arrives. An answer
  names the kind it was given for and is ignored if that is not the head, so a
  question is never answered by a click meant for something else, and a
  `writtenButNotApplied` raised under an open question waits rather than
  replacing it. `AlertPresenter` keeps no state of its own: it asks, shows and
  reports back. Pinned by `onlyOneCallerIsToldToShowAnAlert`,
  `answeringHandsTheNextAlertToTheNextCaller` and
  `anAnswerMeantForAnotherDialogIsIgnored`.
- **State kept outside the model is invisible to SwiftUI.** `activeLayoutID` is
  a stored property written only by `setActiveLayout`, which writes through to
  the one `ActiveLayoutMarker` the model owns. Turning it into a computed
  property over `UserDefaults` silently breaks every view that reads it.
- **`reload()` is the only path that fills `layouts` from the folder, and no edit
  calls it.** An edit updates the list from the value it wrote, so a folder that
  cannot be listed never hides a save that succeeded. It runs at launch and,
  through `refreshFromDisk()`, whenever the settings window becomes key. Pinned
  by `aRenameThatReachedTheDiskIsShownEvenWhenTheFolderCannotBeListed` and
  `anEditTheStoreRefusedIsNotShownAndThenTakenBack`.
- **The app icon must be full-bleed and resized with `sips`.** macOS 26 treats a
  PNG drawn through our own `NSBitmapImageRep` as a legacy icon and puts a light
  plate behind it. The app is `LSUIElement`, so the icon never appears in the
  Dock — Finder, Spotlight and the ⌘Tab-less About box are where it shows.
  See `Design/make-appicon.swift`.

## Verifying UI work

SwiftUI layout claims are cheap to measure and expensive to guess. Host the view
in an `NSHostingView`, read `intrinsicContentSize`, or render it with
`cacheDisplay(in:to:)` and look at the PNG. Measuring settles questions like "is
this text clipped" and "does this row change height" in seconds.

A `List` is the exception, and it wasted an afternoon once: offscreen
`cacheDisplay` renders it blank because `NSTableView` needs a window,
`fittingSize` returns zero, and measuring a row's `Text` outside the list
answers a different question than the one you asked. Put the list in a real
`NSWindow` and spin the run loop.

Behaviour claims about AppKit deserve the same treatment. `NSApplication.activate()`
is cooperative and documented not to guarantee activation; whether a run-loop
block runs under a modal or a tracking menu is a fact, not a guess. A scratch
binary with timestamped log lines settles these in minutes, and this repository
has been wrong twice from reasoning about them instead.
