# Aufblick iOS: context for agents

Native SwiftUI app: whoever opens a protected app lands on Waddle with a few ideas that fit the moment.
They can still open their apps: for a session they choose, followed by an equally long break, or with Reminders after a moment to
think, until the next reminder. This repository is **public**. Never commit secrets, personal data, user feedback
or strategy.

**Plan:** the design, the roadmap and the run log live in the private repository `RaynarGG/wsd-app`,
branch `claude/brave-newton-mc5k1s`, folder `docs/plans/ios/`. Read `design.md` and `roadmap.md` first.

## Layout
| Path | What |
|---|---|
| `Packages/AufblickCore` | All rules. Foundation only, tested on Linux. New logic starts here |
| `App/` | `RootView` with the introduction or the three tabs, SwiftUI screens by feature (`Onboarding`, `Today`, `ToDos`, `Habits`, `Streak`, `Ideas`, `Stickers`, `Settings`, …), `@Observable` models |
| `Shared/` | Screen Time code compiled into the app **and** the extensions |
| `Extensions/` | `Monitor` closes the apps on time, `ShieldConfiguration` draws the shield, `ShieldAction` handles its buttons |
| `UITests/` | Walks every state and takes the screenshots. Shared helpers in `Support.swift` |
| `Compatibility/`, `Performance/`, `Store/` | Tests that only their own workflows copy into the UI tests (see the markers below) |
| `project.yml` | The Xcode project. Info.plist, entitlements and `.xcodeproj` are generated and ignored |

## Commands (all work in the Linux cloud container)
```bash
scripts/core-test.sh                       # seconds; run before every push
scripts/strings.py add focus.title "English" "Deutsch"
scripts/strings.py check                   # both languages present, every text used
scripts/ci.sh                              # result and errors of the macOS build for HEAD
scripts/ci.sh shots DIR                    # its screenshots: look at them. test-steps-1.txt to -3 have the time of every step
```
Markers in a commit message start more: `[measure]` (instead of the build), `[older iphones]` walks through the app on an iPhone SE
with iOS 18.6 and with the newest iOS (`WORKFLOW="Older iPhones" scripts/ci.sh`), `[store pictures]` takes the pictures for the
App Store. `scripts/store-screenshots.py DIR` then loads them and adds the captions from `Store/captions.json`.

There is no Xcode here, so **the macOS build is the only proof that the app compiles.** Run
`scripts/ci.sh` in the background and do something useful meanwhile. Batch your changes, then push.

## Rules
- **Rules live in the core.** Only `Gatekeeper` changes `BlockingState`; app and extensions call it.
  Derive status from timestamps (`BlockingPolicy`), never from a timer that has to fire.
- **Close before you open.** An error may leave apps closed, never open without an end.
- **Every text comes from the string catalog**, in English and German, as a symbol: `Text(.focusStartSession)`.
  English uses title-style capitals for buttons and titles. Copy offers, it never commands or shames.
- **System components first.** System fonts and semantic colors; brand orange only fills the one
  `PrimaryButton` per screen. No glass on content. The sky (`HorizonHero`) is the only showpiece.
- **Accessibility is part of done:** Dynamic Type up to the largest size, VoiceOver labels, 44 pt
  targets, 4.5:1 contrast, nothing by color alone, Reduce Motion respected.
- **Every new screen gets a `DebugScene` and screenshots** in `UITests/ScreenshotTests.swift`, light and
  dark (`-appearance dark`, not `XCUIDevice`). Look at them: a green build once hid that dark mode was off.
- Supporting text uses `Theme.secondaryText`. The system's secondary label misses 4.5:1 on our backgrounds.
- The break is night: `RootView` turns all tabs dark during it and after a spent budget. With Reminders it's never night.
- Waddle has no sad mood. The artwork lives in `Assets.xcassets/Waddle`; sad and worried poses
  exist but stay out.
- **Today is the blocking screen.** The plan if there is one, or else the first open to-do and three rows: a habit, if one is open today, and ideas. Then the
  way into the apps, quiet but never hidden. **One row is open and has the one orange button**: the to-do, or else the habit or the
  first idea, or the one someone tapped (`TodayState.openOffer`). The shield names the plan or the first row
  (`TodayState.offerOnShield`).
- **The list lives in its own tab.** Today shows exactly one to-do, the first open one, ready to begin. No second one, no line
  to write in and no notice about the list. Without an open to-do, Today only has its three rows. Only that one, and one picked under
  "And Afterwards?", get into `TodayState` and so to the shield, and they leave it when they're done or deleted.
  `toDosStayInTheirList` checks that.
- **Habits** (`Habit`, `HabitList`) have a text and weekdays, no count, no end, no reminder. Today has at most one (`TodayState.habit`),
  in the first of the three rows. Every visit brings the next one, "Other Ideas" doesn't, and a plan keeps its own. A habit has no "Not for Me".
  One begun or chosen before midnight counts for that evening, even with a session in between (`Plan.chosenAt`), ideas and to-dos for the day they're done. Changed weekdays count from today on, so
  no earlier day looks missed. The shield gets the next habit for today and the first one of each weekday (`storedHabits`), because it has to name the
  right one on a day on which nobody has opened Aufblick yet. No other habit goes there.
- **The streak** (`DayRecord`, `Streak`) counts days on which one thing was finished, whatever happened with the apps. Today never ends it. An
  empty circle is all a missed day gets: no red, no cross, no word about a loss. Taking back a check takes the day along if nothing
  else was finished on it, and only on the same day. Deleting never does. What it was is only kept for two days, as an id. Whatever finishes something goes
  through `Agenda`, or it doesn't count. `addEarlierDays` runs once after an update from 1.1.0.
- **Interests order ideas, they never filter them** (`TodayState.ideas`). Up to two of the three rows go to the chosen ones,
  the rest to whoever is next in line among the others, and what was on offer last rests. Every trip to the background is a
  new visit, so one matching idea stays for the next one: if two or more fit, every visit shows at least one. A single one
  may take turns with others. `ManyVisitsTests` simulates that for all interests, times of day and energies.
- **"Not for Me" is no judgement.** It waits in a menu on the open idea, away from the orange button. The undo row stays until
  other ideas are on offer or the user leaves. After that, the settings list what is hidden. If only hidden ideas would fit,
  Today says so and leads there, and the shield names none. An hour or energy that doesn't fit is never ignored for it.
- **What someone reached for** (`Reach`) stands above "Start Session" and in the picker, for five minutes. Never at
  the top, where it would feel like being caught, and never next to the emergency pass. Choosing an offer or closing the
  picker ends it, but not the app going to the background. Aufblick doesn't learn the name: the token stays opaque data
  and is never logged. Once it's too old it's deleted, if Aufblick is closed the next time it opens.
- **A moment to think** (`Wait`) comes before the apps: 5 s for a session or with Reminders, 15 s for the emergency pass. `Gatekeeper` checks
  it, on a clock that nobody can set. It belongs to one opening of the question: another length lets it go on, because
  that's what it's for, while closing, leaving the app or setting out again starts a new one. Turning back never waits.
  The shield before iOS 26.5 can't show a wait.
- **The start button is gray and still while it waits** (`WaitingButton`), and orange at once when it works. No seconds and nothing
  that moves, because people only stare at it. VoiceOver says what it waits for. The offers under "And Afterwards?" appear one after
  the other meanwhile (`Wait.rowsShown`), in room that is kept from the start. One that isn't there yet doesn't react to taps.
  With VoiceOver, all are there at once. If Screen Time refuses, the question stays, so nobody waits twice for it.
- **"And Afterwards?"** (`Agenda.offersForAfterwards`, `AfterwardsPicker`) stands below the lengths and is never required. The
  heading doesn't begin a sentence, because no beginning fits every title, least of all a to-do.
  "Decide Later" is chosen already, unless something is under way. The plan counts from the end of the session
  (`Plan.phase`): `later`, then `ready` for whoever has to start a countdown or open the list, or else `underWay`. In a
  session started in Aufblick, a countdown never runs behind it, and starting without a choice ends what was under way. Before
  iOS 26.5, one started from the shield asks nothing and leaves the plan as it is (`ShieldActionExtension`).
- **Say what really follows.** Whoever names a break asks `SessionRules.statusAfterSession` first, because a session that
  uses up the budget ends the day. The question on the way in closes when it leads nowhere any more (`isOpen`).
- **Two blocking methods** (`BlockingMethod`). "Choose a Time" is the deal with session, break, budget and pass. With "Reminders",
  the apps open for 5 to 30 minutes, then the shield is the next reminder. Whatever speaks of a break, a budget, a session or
  the pass has to ask for the method first. `BlockingStatus` has its own cases for Reminders, so a `switch` can't forget it.
  A method this version doesn't know counts as "Choose a Time", the stricter one.
- **With Reminders nothing is locked**, because there's no deal to protect. Another method closes the apps that were open until the next
  reminder, and another interval counts from the next time on. Minutes with Reminders don't count toward the budget, but what was used
  before stays used. So going back to a spent budget ends the day and needs a yes. An early callback also ends the interval in the state
  (`closeAfterCallback`), or whoever sees the reminder would have to wait for the exact end.
- **No "And Afterwards?" with Reminders**, because nothing ends there. What was under way waits for the next reminder, which brings it up
  once (`Agenda.setAside`). If the apps close earlier than planned, its turn is then (`bringPlanForward`).
- **Method, budget and protected apps only change while a session could start** (`SettingsLock`). Not during a session either:
  its break is already part of the deal, and raising the budget then would skip the limit. The settings say why. Both
  are checked when they're saved, not only when a screen opens. While the lock is on, `changeProtectedApps` lets apps
  onto the list but none off it, so someone without any can always start.
- **iOS closes 50 single apps and 50 websites at once** (`shieldLimit`, Apple's documentation of `ShieldSettings`), and developers report
  that with one more it silently closes none. So `Gatekeeper` refuses a longer choice, and nothing changes. While the settings are
  locked, the earlier list counts too, and categories are the way on. `Protection.chooseAgainNote` never claims protection for a longer
  list that an old version stored: any choice replaces it, even during a break, because otherwise none would fit.
- **A slip is free.** Method, interval and budget count once the settings close (`BlockingSettings`). What would end the day
  needs a yes, which only the question behind "Done" gives: swiping down is off meanwhile, and leaving the app drops all of it.
- **The page "Help & Privacy" only claims what the code does.** New data, a library or a network call changes it too.
- **Web pages** (privacy policy, help) have their addresses only in `WebPage` in the core, one for each language. The app
  opens them in the browser through `WebLink` and never loads them itself. `strings.py` doesn't know them, so a new language
  needs its pages there too. They're online since version 1.0.0, in the folder `aufblick` of the repository `wsd-privacy`. Publishing
  a change there takes the owner's yes.
- **To-dos never nag.** No overdue, no "still open". Deleting can be undone until the user leaves the list, without a
  timer. The plan comes back as well, unless the user chose something else meanwhile. So replace the state with `Agenda.reload`, never with a new `Agenda`.
- **Nothing written gets lost.** Text goes through `GrowingTextField`, whose `onLeave` saves it on every way out:
  a tap elsewhere, a field that disappears, the app in the background. If the list can't be opened, its tab says so
  (`ToDoTrouble`), never overwrites it and tries again in `TodayModel.refresh()`.
- **A list that wasn't read is not an empty one** (`ToDoList.unread`). Until it's read, a plan from it and the first to-do stay
  as they were stored, on Today and on the shield. So Today asks `TodayState.firstToDo`, never the list. What someone checks off
  meanwhile is remembered in memory, like what they write, and checked off in the list once it's there (`putFirst`).
- **Habits and days are files of their own** (`UserFile`, `Storage` in the core), each written as a whole. The same rules as for the list: unread isn't empty,
  what can't be read is never overwritten, and what happens meanwhile is added later (`HabitList.putFirst`, `DayRecord.read`). A new file
  belongs into `UserFile`, so that `Onboarding.hasBeenUsed` knows it.
- **The introduction shows once** (`Onboarding`, `App/Onboarding`): the deal, the interests, the apps. `OnboardingStore.begin` comes
  before anything else reads or saves, because any stored data means that someone used Aufblick before and skips it. That's
  never written down for them, so their data stays the only proof: keep `hasBeenUsed` for good, and never drop or rename one of its
  places without saving the finished state first. Every step is saved, and choosing apps ends it.
- **iOS may start the app before the first unlock after a restart**, when stored data may look empty without an error. So don't write
  because something is missing, and read it again in the models' `refresh()`. `-apps late` shows that for the protected apps.
- **Aufblick works without protected apps or the permission.** Today then has the to-do and the ideas, and `ChooseAppsSection`
  where the way into the apps would be. If someone took the permission back, it stands above them.
- **Stickers for WhatsApp** (`Stickers` in the core and in `App`). `StickerPack` can't be made if it breaks a limit of WhatsApp, and `WhatsApp`
  decides about the order: installed, pasteboard, open. The pasteboard is only touched after a tap and never without WhatsApp, and the
  pack's `identifier` never changes. Nobody tells us whether someone keeps the stickers, so nothing in Aufblick says so. If protected
  apps are closed, the page says how they open (`WayToWhatsApp`), always with an "if", because Aufblick doesn't know whether WhatsApp is one.
- The stickers show looks of Waddle that stay out of the rest of the app (`scrolling`, `dizzy`). `App/Resources/Stickers` is copied as a folder, because Xcode
  would change the PNG. The files are Android's, and the core tests check the real ones, so `core-test.sh` shows Docker the whole repository.
- Tabs and screens ship with content or not at all.
- No third-party dependencies, no analytics, no network calls.
- Never skip, disable or loosen a test to get a green build.

## Good to know
- Screen Time may call back a few seconds early. So its callbacks use `closeAfterCallback`, and the shield, drawn at that very
  moment, uses `statusForShield`. The app uses `closeIfDue` and `status`, or whoever looks at Aufblick in the last seconds of a
  session would lose them.
- `-wait 0` skips the moment to think, which is the default in the UI tests. A long one is for looking at it, and without
  the argument it takes as long as in the app. With `-refuse 1`, Screen Time doesn't open the apps the first time.
- `DeviceActivitySchedule` rejects intervals under 15 minutes. `MonitorPlan` stretches short sessions
  and closes on the warning.
- The shield is Apple's: icon, title, subtitle, two buttons. Since iOS 26.5 its main button can open Aufblick
  (`openParentalControlsApp`), before that it starts a session (`ShieldButton`). The shield has been seen on a real
  iPhone; whether its button works there is still unknown. Another open source app reports that it does, with the same
  kind of permission (github.com/builtbyd3v/lock-in, `docs/architecture.md`).
- iOS dims the shield's background with a light or dark material and draws its main label white. So text uses
  `UIColor.label`, never an asset or closure color. No screenshot shows this: check changes on an iPhone.
- `Label(token)` is drawn by iOS. Developers report that its font and color can't be set, and that it keeps its old
  style after a switch between light and dark (developer.apple.com/forums/thread/726330). In the simulator it stays empty
  for an unknown token. That this also happens with real ones, and that it ignores a color scheme forced by the app, is
  only known from search results (threads 723651 and 732567 didn't load), so nobody here has read a source for it. It
  stands on its own, not inside a button, and everything has to work without it.
- According to Apple's documentation, the shield configuration extension, and only that, gets the name of an app
  (`Application.localizedDisplayName`). We never read it, and the privacy page relies on that.
- Taking an app off the list opens it right away, so `AppChooser` doesn't open the picker during a break. The exception: someone
  withdrew the permission and gave it back. Apple's documentation says that this voids the tokens chosen before, and nothing tells
  whether it's true. So `Protection.shouldChooseAgain` asks for the apps once more, on Today and in the settings, even during a
  break: `Gatekeeper` only adds to the list then, so it's no way out. It never claims that the apps are open or closed. Untested on
  an iPhone. `-scene withdrawn` gives the permission back in Aufblick, `-permission returns` in the iOS Settings.
- Whether the permission was gone is up to `PermissionDoubts`. iOS doesn't always say "denied", a developer reports "not determined"
  after a new start (forums/thread/747915). But right after the start, that may just be wrong. So a permission that comes back only
  raises doubts if someone was away meanwhile, because nobody can give it back in the iOS Settings otherwise.
  `-permission returnsUnsaid` and `late` show both. `RootView` also listens to iOS while Aufblick is open.
- `-picks tooMany` and `asManyAsFit` open Apple's picker and then count made-up tokens as ticked, `-apps tooMany` stores them.
  In the simulator, the picker always gives back an empty choice, even with a category ticked. So nothing there shows whether
  someone finds their ticks again after "Back to Selection". Aufblick hands the whole choice back to the picker.
- The first sheet after a start can be late: in 714 taps on "Start Session" none got lost, but one question took 42 seconds to
  appear, in a new simulator. So look at what the Mac was doing before you doubt a button.
- Never compare tokens: the shield sometimes gets another one than the picker (forums/thread/814571), and for a
  protected category only the category's.
- The simulator has no tokens. `-reached example` shows a stand-in (`DebugReach`), so its screenshots only prove the
  layout.
- App and shield are separate processes. `TodayState` shuffles with its own seed, so both show the same idea.
- Rules for the list live in `ToDoList` and `Agenda`, SwiftData only stores the result (`ToDoStore`). Its file lies
  in the app group, so a widget can read it later without a migration. The shield can't, so the first and a planned to-do are copied
  into `TodayState`. A new field there also belongs into its `init(from:)`, which reads each one for itself, so one that
  is missing or from a later version doesn't take the others along. A field that's gone leaves with the next change. Ideas and interests are stored by name, and
  names from later versions survive. So don't rename an `IdeaID` or `Interest`.
- Return in a growing field arrives as a new line in the text. `TypedReturn` tells it from a pasted list.
- `-afterwards tidyUp` starts with a plan for after the session of the scene, `-doing tidyUp` with one under way. `toDo`
  instead of an idea takes the first one of the list.
- `-todos many` (or `few`, `broken`, `locked`, `file`, …) fills the list in previews and UI tests, see `DebugToDos`.
- `-habits few` (or `many`, `broken`, `late`, `locked`, `full`, `file`, …) fills the habits, see `DebugHabits`, and `-streak 3` the three days before
  today, with five in a row earlier (`broken`, `file`, `newFile`). Without them, both are empty. `-doing habit` and `-afterwards habit` plan the first one.
- The calendar of a habit stops growing at the largest normal text size and the seven circles a little later, because seven columns have no room for
  more. Everything they show is also there as text or as a label. `MonthCalendar` is only built again when something in it changes.
- `-method reminders` shows every scene in the other method. `session` and `closing` are the time until the next reminder then, and
  `pause` and `limit` look like `ready`.
- `-interests sport,music` and `-hidden run,dishes` (or `-hidden all`) set both.
- `-scene firstStart` shows the introduction, all other scenes start after it. `-onboarding kept` goes on where the last launch
  ended, `-permission denied` refuses the permission, and `-picks example` answers instead of Apple's picker.
- `-size small` draws the app as large as on an iPhone SE, because the build only has one simulator. Bars and safe areas are
  still those of the large one, so it only proves the layout of the pages.
- `-whatsapp installed` (or `missing`, `refused`, `late`: installed while Aufblick was in the background) stands in for WhatsApp, which the simulator doesn't
  have. It really writes to the pasteboard and stops the app if the pack isn't there afterwards, and then opens the iOS Settings. Whether WhatsApp takes it only an iPhone can show.
- `InterestPicker` is only the rows, so settings and introduction put them into their own lists.
- A `Binding(get:set:)` in a view stopped the Mac build without any error message (Xcode 26.6), most likely a crash of
  the compiler. A plain `@State` with `onChange` builds. If it happens again, `scripts/ci.sh` shows what it was working on.
- For the UI tests it's always about 2 PM, because the ideas depend on the time of day.
- Today has a navigation bar without a title. `HorizonHero` puts Waddle's line next to the gear. `ClockCover`, a strip in
  the color of the sky, keeps scrolled text out of the clock. Once the sky is gone, the hard scroll edge does: the soft
  one lets large text run through the clock. The hard one tints the sky even at the top, so it's hidden until then. It only
  covers 44 pt below the clock, less than the bar's area on iOS 26.
- **Whatever changes every second goes through `EverySecond`**, never `Text(timerInterval:)` or a `TimelineView`. Inside
  another `TimelineView`, such a clock from the system made SwiftUI draw the whole screen again for every frame: 62 to 94 %
  of a processor core in the simulator while nobody touched anything, and 0.5 % or less without the outer one. So
  `RootView` has none either: it sleeps until its `Moment` is over. An explicit schedule also skips its last date and then
  keeps the processor busy (developer.apple.com/forums/thread/747598).
- Nothing may follow the scroll position itself, because that's work for every frame. Turn it into a Bool in
  `onScrollGeometryChange`, and keep that in a small modifier (`ClearClock`), or all rows are built again meanwhile.
- `[measure]` in a commit message measures resting and scrolling instead of building (`performance.yml`).
  Such a commit has no build of its own, so the one before it has to be green.
- A sheet that opened during the break stays dark when the break ends. It needs its own `preferredColorScheme`.
- iOS 26 draws a disabled `Stepper` like one that works. So the budget is plain text while it can't change.
- The Dynamic Type audit also reports text that the screen's lower edge cuts in half at one of the sizes it tries. Look
  at the recording before you doubt the font.
  Text above the rows of a page doesn't get there. Measured with eleven kinds of rows: only the place counts, not how a row
  is built. Even a plain `NavigationLink` is reported if it begins below about 566 pt and leaves the screen with larger text.
  So the settings have no room for another row (with the stickers, the last one begins at about 508 pt, or 560 pt with "Hidden Ideas", which no audit covers), and links stand above the facts of a page. A list also drops rows that left the screen:
  on the page of the blocking method, the audit reported a number that began at 390 pt. In a `ScrollView` with a `VStack`, like on Today,
  they stay, so that page is none.
- So the habits are only a `List` once there are any. Without them, the tab is a `ScrollView`, and its audits use `-habits one`.
- `.accessibilityElement(children: .ignore)` on a framed number was only as large as the number, and the audits reported its hit area and its fixed
  size. An overlay that is the element itself fills the frame (`spokenDay`).
- The steps of a failed audit say which elements it found ("Found: …").
- A tap gesture around a text field that focuses it put the cursor in front of the text. So names are buttons that become a field, as in
  the to-dos.
- In a `List`, iOS wraps a `Label` of several lines around its icon at the accessibility sizes, and the audit then calls
  complete text clipped. So the icon goes there (`ToDoNotice`, `InterestPicker`). When only the icon of `ToDoNotice` went but
  the rest stayed a `Label` at smaller sizes, the audit reported its size as fixed. Now the text is the same view at all sizes.
- `isHittable` is true for a button that is mostly behind the tab bar or the lower edge, but the tap goes elsewhere. UI tests
  use `scroll(downTo:in:)`.
- The audit takes text for clipped when a sheet jumps while it changes the text size. So no `.height` detent may be higher
  than the screen at any size (`SessionPicker`).
- All audits run in English. The only one in German reported a sentence as clipped that the recordings showed complete at
  every size, at one of them partly behind the tab bar. The cause is unknown. German text is checked in the pictures.
- A test that opens another app has to close it (`testTheWebPages`), or the way back to it stands next to the clock in all
  later tests on that Mac. An audit failed in such a build.
- Three Macs share the UI tests (`scripts/split-ui-tests.py`). So no test may rely on another one having run before.
- **SwiftUI asks for colors on a thread of its own during animations.** A closure bound to the main actor, which is the
  app's default, stops the app there. That was `UIColor { traits in … }` in `Theme`, up to version 0.5.0. So whatever
  UIKit calls back must be `nonisolated`, and `@Sendable` makes the compiler check it. While the app starts,
  don't ask UIKit for colors on another thread or for an image (`UIImage(systemName:)`), not even in debug code: the accent
  color then turned blue in the pictures. `expectOurAccentColor` checks it.
- Tests can pass although the app crashed. So the build looks for crash logs, fails if there is one of Aufblick, and puts
  it among the screenshots (`Crash Log …`).
- A failed UI test leaves a screen recording among the screenshots. Take frames from it with `ffmpeg` before you guess.
  Some Macs are twice as slow as others, so a fixed wait that just fits will fail one day.
- Scene changes are handled in `RootView`, because a hidden tab can miss them.
- At the largest text size, a German word that's wider than its row can end in dots ("aufschre…") instead of breaking, and
  `fixedSize(horizontal: false, vertical: true)` doesn't help. So ideas have no icon at the accessibility sizes, which makes room.
  A soft hyphen in `settings.method` made it worse: then even the large iPhone showed "Blo-ckierm…". So that row only says "Methode".
- Ideas: rules in `IdeaCatalog`, texts in `App/Ideas/IdeaTexts.swift`, also compiled into the shield. Every interest has small
  ones for little energy at every hour (`aTiredPersonFindsSomethingToo`). What fits late at night needs no light and no noise.
- The shield only names the idea on top. So `TodayState` remembers who was there (`storedOnTop`), or half of the ideas would only
  ever stand below the same others.
- `testflight.yml` uploads commits marked `[testflight]`. Only the lead marks one, after a green build and a review,
  and raises `MARKETING_VERSION` when testers get something new.
- The app and UI tests compile with different default actor isolation (`project.yml`). Code in
  `Shared/` must say `nonisolated` explicitly.
- In the cloud, the `apple-design` skill has only its `SKILL.md`, without the HIG pages it refers to.
  Apply its five lenses, but don't quote guideline pages you haven't opened.
