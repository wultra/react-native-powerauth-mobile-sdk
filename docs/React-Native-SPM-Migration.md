# Migrating React Native from CocoaPods to Swift Package Manager

New React Native 0.89 apps created on macOS with the default Community CLI settings already use Swift Package Manager (SwiftPM). If your app uses SwiftPM, follow [Installation](Installation.md) and skip the conversion below.

Upgrading React Native alone does not convert an existing CocoaPods project. CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager.

## Convert an existing app

1. Use React Native 0.88 or later and Community CLI 21 or later. The 0.89 template includes both the CLI and the matching `@react-native/community-cli-plugin`. If you maintain an older project, align these dependencies with your React Native version.
2. Check that every native iOS dependency supports SwiftPM. Migrate any pods you added manually before removing CocoaPods. Install the updated PowerAuth SDK without running `pod install`.
3. Keep CocoaPods available for this last step. From the app root, run the following command. If you use Bundler, prefix it with `bundle exec`.

   ```sh
   npx react-native spm add --deintegrate
   ```

   The command runs `pod deintegrate` and adds Swift packages to the Xcode project. React Native 0.89 leaves the Podfile and workspace on disk. Remove `ios/Podfile`, `ios/Podfile.lock`, `ios/Pods/` and the old `.xcworkspace` if they served only CocoaPods. Open the `.xcodeproj` directly.
4. Commit the updated Xcode project, including `.spm-injected.json` and the shared scheme, along with `ios/ReactNativeSPM/` and the generated ignore rules. Run `npx react-native run-ios` to check the app.

## Fresh clones, React Native upgrades and CI

After installing JavaScript dependencies, run the following command from the app root before building. In CI it replaces `pod install` and any Ruby setup used only for CocoaPods.

```sh
npx react-native spm update
```

This downloads the React Native frameworks and regenerates the local packages. Ordinary builds sync native modules automatically. PowerAuth resolves its native `PowerAuth2` dependency through SwiftPM.

## Troubleshooting

- If the CLI cannot find the iOS project, check that Community CLI 21 or later is installed and that an obsolete CocoaPods workspace is not taking precedence.
- If Xcode reports duplicate or outdated codegen headers after migration, move `ios/build/generated` aside and run `npx react-native spm update` again.
- If a dependency has no `Package.swift`, update it to a SwiftPM-compatible version or replace it.
- If `pod install` reports that PowerAuth no longer supports CocoaPods, remove that step from your build. Keep the SDK’s podspec in the npm package. The Community CLI uses it to discover the iOS module even with SwiftPM.
