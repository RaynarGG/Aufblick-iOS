# Aufblick for iOS

Decide how long you scroll. You choose the apps to protect and start a session of the length you want.
Afterwards they take a break of the same length.

Built with SwiftUI and Apple's Screen Time API. Your choices stay on the device.

## Build
Requires Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate        # creates Aufblick.xcodeproj from project.yml
scripts/core-test.sh     # tests the rules, also on Linux (needs Docker there)
```

The simulator has no Screen Time. Add the launch argument `-scene ready` (or `firstStart`, `setup`,
`session`, `pause`, `limit`) to see the app in that state,
and `-todos many` for a filled list. Blocking real apps needs an iPhone and a development team.
