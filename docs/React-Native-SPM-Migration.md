# Migrating React Native from CocoaPods to Swift Package Manager

The React Native SDK integrates with iOS through Swift Package Manager (SwiftPM) only. CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager. If your React Native app installs the SDK with CocoaPods, migrate it to SwiftPM before you update the SDK.

<!-- begin box info -->
This guide applies to React Native only. The Cordova plugin requires cordova-ios 8 or later, which integrates it with SwiftPM without extra steps.
<!-- end -->

## Requirements

- React Native 0.88 or later.
- React Native Community CLI 21 or later.
- Swift Package Manager support in every React Native library with native iOS code in your app.

## Migration Steps

### 1. Update the Community CLI

Install the SwiftPM-aware Community CLI, so that `react-native run-ios` finds the Xcode project after you remove the `Podfile`. Keep the Community CLI packages at the same version, and match `@react-native/community-cli-plugin` to your installed React Native version:

```sh
npm install --save-dev --save-exact \
  @react-native-community/cli@21.0.0 \
  @react-native-community/cli-platform-ios@21.0.0 \
  @react-native-community/cli-platform-android@21.0.0 \
  "@react-native/community-cli-plugin@$(node -p "require('react-native/package.json').version")"
```

Omit the Android package for an iOS-only app. Use your package manager's equivalent command if needed.

### 2. Update the SDK

Update `react-native-powerauth-mobile-sdk` to the first version that requires SwiftPM (see the [Changelog](Changelog.md)). Do not run `pod install` afterwards.

### 3. Convert the Xcode project

Keep CocoaPods installed for this step, and run from the application root:

```sh
npx react-native spm add --deintegrate
```

The command runs `pod deintegrate`, removes the React Native integration from the `Podfile`, and adds React Native and the autolinked libraries to your Xcode project as Swift packages. If your project uses Bundler, prefix the command with `bundle exec`.

If the command reports that a library has no `Package.swift`, that library does not support SwiftPM yet. Update it to a version that does, generate one with `npx react-native spm scaffold` and persist it with a patch, or replace the library.

### 4. Remove the CocoaPods files

Delete `ios/Podfile`, `ios/Podfile.lock`, and `ios/Pods/`. Delete the `.xcworkspace` too if CocoaPods was its only purpose, and from then on open and build `ios/<YourApp>.xcodeproj`. Commit the updated Xcode project, the generated `ios/ReactNativeSPM/` folder, and the `.gitignore` entries that `react-native spm` adds.

### 5. Restore the integration after a clone and in CI

The Swift packages refer to generated files that are not committed. After a fresh clone, after you update React Native, and in CI, run this before you build:

```sh
npx react-native spm
```

In CI, replace `pod install` and any Ruby or Bundler setup that only served CocoaPods with this command. To speed up CI, you can cache `~/Library/Caches/ReactNative/spm-artifacts`, where React Native keeps its prebuilt frameworks.

## Notes

- The SDK resolves its native `PowerAuth2` dependency through SwiftPM automatically. Do not add the PowerAuth or React Native packages to Xcode manually.
- The SDK package still contains `react-native-powerauth-mobile-sdk.podspec`, because the Community CLI detects a library's iOS code through its podspec, including for SwiftPM apps. Do not remove it.
- React Native marks its SwiftPM integration as experimental, so its commands and generated layouts may change in future React Native releases.

## Troubleshooting

### `pod install` fails with "react-native-powerauth-mobile-sdk no longer supports CocoaPods"

Your app still integrates React Native with CocoaPods. Follow the [migration steps](#migration-steps).

### `react-native run-ios` cannot find the iOS project

Update the Community CLI to version 21 or later (see [step 1](#1-update-the-community-cli)).

### Xcode cannot resolve package dependencies

Run `npx react-native spm` from the application root to regenerate the SwiftPM integration, then build again.

## Read Next

- [Installation](Installation.md)
- [Migration Instructions](Migration-Instructions.md)
