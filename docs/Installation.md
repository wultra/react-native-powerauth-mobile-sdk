# Installation

- [Installation for React-Native](#react-native-installation)
- [Installation for Cordova](#cordova-installation)

## React-Native Installation

### Supported Platforms

The library is available for the following __React Native (0.88+)__ platforms:

- __Android 7.0 (API 24)__ and newer
- __iOS 15.1__ and newer

### How To Install

If your app uses CocoaPods, follow the [Swift Package Manager migration guide](React-Native-SPM-Migration.md) before updating the SDK. CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager.

#### 1. Install the package via npm
```sh
npm i react-native-powerauth-mobile-sdk --save
```

#### 2. Configure iOS with Swift Package Manager

New React Native 0.89 apps created on macOS with the default Community CLI settings use Swift Package Manager. Run `npx react-native run-ios` to build the app. React Native autolinks the SDK and resolves its native `PowerAuth2` dependency.

After a fresh clone, after upgrading React Native, and in CI, run `npx react-native spm update` from the application root before building to download the React Native frameworks.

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

On iOS, the plugin integrates with Swift Package Manager and resolves its native `PowerAuth2` dependency automatically. CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager. cordova-ios 7, which integrates plugins with CocoaPods, is not supported. If your app uses it, update the iOS platform before you add the plugin:

```sh
cordova platform remove ios
cordova platform add ios@8
```

#### 1. Install the plugin via the cordova plugin installer
```sh
cordova plugin add cordova-powerauth-mobile-sdk
```

#### 2. Start using PowerAuth classes

```typescript
const powerAuth = new PowerAuth("my-test-instance");
```

## Read Next

- [Configuration](./Configuration.md)
