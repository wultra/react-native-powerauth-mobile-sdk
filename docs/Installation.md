# Installation

- [Installation for React-Native](#react-native-installation)
- [Installation for Cordova](#cordova-installation)

## React-Native Installation

### Supported Platforms

The library is available for the following __React Native (0.88+)__ platforms:

- __Android 7.0 (API 24)__ and newer
- __iOS 15.1__ and newer

### How To Install

#### 1. Install the package via npm
```sh
npm i react-native-powerauth-mobile-sdk --save
```

#### 2. Configure iOS with Swift Package Manager

On iOS, the SDK integrates with Swift Package Manager (SwiftPM) only. CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager. `pod install` fails with a pointer to the migration guide.

1. Use React Native Community CLI 21 or later, so that `react-native run-ios` finds the Xcode project without a `Podfile`. Keep the Community CLI packages at the same version, and match `@react-native/community-cli-plugin` to your React Native version:

   ```sh
   npm install --save-dev --save-exact \
     @react-native-community/cli@21.0.0 \
     @react-native-community/cli-platform-ios@21.0.0 \
     @react-native-community/cli-platform-android@21.0.0 \
     "@react-native/community-cli-plugin@$(node -p "require('react-native/package.json').version")"
   ```

2. If your app still uses CocoaPods, which the React Native template does by default, convert it once from the application root, and then delete `ios/Podfile`, `ios/Podfile.lock`, and `ios/Pods/`:

   ```sh
   npx react-native spm add --deintegrate
   ```

3. After a fresh clone and in CI, restore the generated SwiftPM integration before you build:

   ```sh
   npx react-native spm
   ```

Every React Native library with native iOS code in your app must support SwiftPM. See [Migrating React Native from CocoaPods to Swift Package Manager](React-Native-SPM-Migration.md) for details and troubleshooting.

The SDK supplies its native `PowerAuth2` dependency automatically; do not add the package manually. React Native marks its SwiftPM integration as experimental, so its commands and generated layouts may change in future React Native releases.

#### 3. Import PowerAuth in your js/ts files

```typescript
import { PowerAuth, PowerAuthAuthentication, PowerAuthError } from 'react-native-powerauth-mobile-sdk';
```

## Cordova Installation

### Supported Platforms

The library is available for the following __Apache Cordova (>=12.0.0)__ platforms:

- __Android 7.0 (API 24)__ and newer (cordova-android version >=12.0.0)
- __iOS 15.0__ and newer (cordova-ios version >=8.0.0)

### How To Install

#### 1. Install the plugin via the cordova plugin installer
```sh
cordova plugin add cordova-powerauth-mobile-sdk
```

On iOS, the plugin integrates with Swift Package Manager and resolves its native `PowerAuth2` dependency automatically. CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager. cordova-ios 7, which integrates plugins with CocoaPods, is not supported. If your app uses it, update the iOS platform before you add the plugin:

```sh
cordova platform remove ios
cordova platform add ios@8
```

#### 2. Start using PowerAuth classes

```typescript
const powerAuth = new PowerAuth("my-test-instance");
```

## Read Next

- [Configuration](./Configuration.md)
