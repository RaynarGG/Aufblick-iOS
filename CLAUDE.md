# Aufblick iOS: context for agents

Native SwiftUI app: people protect apps, open them for a session they choose, then the apps take an
equally long break. This repository is **public**. Never commit secrets, personal data, user feedback
or strategy.

**Plan:** the design, the roadmap and the run log live in the private repository `RaynarGG/wsd-app`,
branch `claude/brave-newton-mc5k1s`, folder `docs/plans/ios/`. Read `design.md` and `roadmap.md` first.

## Layout
| Path | What |
|---|---|
| `Packages/AufblickCore` | All rules. Foundation only, tested on Linux. New logic starts here |
| `App/` | SwiftUI screens by feature (`Focus`, `Protection`, …), `@Observable` models |
| `Shared/` | Screen Time code compiled into the app **and** the extensions |
| `Extensions/` | `Monitor` closes the apps on time, `ShieldConfiguration` draws the shield, `ShieldAction` handles its buttons |
| `UITests/` | Walks every state and takes the screenshots |
| `project.yml` | The Xcode project. Info.plist, entitlements and `.xcodeproj` are generated and ignored |

## Commands (all work in the Linux cloud container)
```bash
scripts/core-test.sh                       # seconds; run before every push
scripts/strings.py add focus.title "English" "Deutsch"
scripts/strings.py check                   # both languages present, every text used
scripts/ci.sh                              # result and errors of the macOS build for HEAD
scripts/ci.sh shots DIR                    # its screenshots: look at them
```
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
- The break is night: `FocusView` turns the whole screen dark while apps are closed.
- Waddle has no sad mood. Tabs and screens ship with content or not at all.
- No third-party dependencies, no analytics, no network calls.
- Never skip, disable or loosen a test to get a green build.

## Good to know
- `DeviceActivitySchedule` rejects intervals under 15 minutes. `MonitorPlan` stretches short sessions
  and closes on the warning.
- The shield can't open the app and has two buttons, so its main button starts a session directly.
- The app and UI tests compile with different default actor isolation (`project.yml`). Code in
  `Shared/` must say `nonisolated` explicitly.
- In the cloud, the `apple-design` skill has only its `SKILL.md`, without the HIG pages it refers to.
  Apply its five lenses, but don't quote guideline pages you haven't opened.
