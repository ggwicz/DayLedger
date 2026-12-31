# DayLedger

DayLedger is a macOS app that records your screen and turns each day into a timeline of what you worked on.

## Requirements

- macOS 14.0 or later
- Xcode with the macOS SDK

## Build

```sh
xcodebuild -resolvePackageDependencies -project DayLedger/DayLedger.xcodeproj -scheme DayLedger
xcodebuild build -project DayLedger/DayLedger.xcodeproj -scheme DayLedger -configuration Debug -destination 'platform=macOS'
```

The build is signed ad hoc and needs no developer account.

## Signing

An ad hoc signature differs from build to build, so macOS can ask for the Screen Recording permission again after a rebuild. To keep the permission, sign with your own team:

1. Copy `DayLedger/Config/LocalSecrets.xcconfig.example` to `DayLedger/Config/LocalSecrets.xcconfig`.
2. Set `DEVELOPMENT_TEAM` to your team ID.

Git ignores the local file. A team with no matching certificate on this Mac fails the build with Xcode's own signing error.

## Command-line tool

The app bundles `dayledger`, a command-line tool and MCP server that reads the timeline and, when you allow it in Settings, edits it. Install the terminal command from the app's Settings, then run `dayledger help` for the command list.

## License

MIT. See [LICENSE](LICENSE).

DayLedger is a fork of [Dayflow](https://github.com/JerryZLiu/Dayflow) by Jerry Liu, used under the MIT License.
