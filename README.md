# Aufblick for iOS

Decide how long you scroll. You choose the apps to protect and start a session of the length you want.
Afterwards they take a break of the same length. Or you choose reminders: take a moment, go on,
and after a while the next reminder comes.

Built with SwiftUI and Apple's Screen Time API. To-dos, habits and a streak help with what comes instead. Everything stays on the device.
Waddle the penguin also comes as stickers for WhatsApp.

## Build
Requires Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate        # creates Aufblick.xcodeproj from project.yml
scripts/core-test.sh     # tests the rules, also on Linux (needs Docker there)
```

The simulator has no Screen Time. Add the launch argument `-scene ready` (or `firstStart`, `setup`,
`session`, `pause`, `limit`) to see the app in that state,
`-method reminders` for the same state with the other blocking method,
and `-todos many`, `-habits many` and `-streak 3` for filled lists and a streak. `-habits fullAtFirst` shows what happens
when the iPhone has no room left until the app was in the background. `-whatsapp installed` (or `missing`, `refused`) stands in for WhatsApp, and the iOS Settings open instead of it.
Blocking real apps needs an iPhone and a development team.
