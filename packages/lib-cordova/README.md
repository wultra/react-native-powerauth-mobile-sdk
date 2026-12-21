# PowerAuth Mobile SDK for Cordova

`cordova-powerauth-mobile-sdk` connects Apache Cordova apps on Android and iOS to the [PowerAuth](https://www.wultra.com/mobile-security-suite) service. It wraps the native PowerAuth SDKs and provides device activation, request authentication, biometry, and end-to-end encryption.

Using React Native? Install [`react-native-powerauth-mobile-sdk`](https://www.npmjs.com/package/react-native-powerauth-mobile-sdk) instead.

## Installation

```sh
cordova plugin add cordova-powerauth-mobile-sdk
```

iOS might require additional setup. See **Installation** in the [documentation](https://developers.wultra.com/components/react-native-powerauth-mobile-sdk/) for the steps and the supported platform versions.

## Usage

The plugin exposes its classes as globals, so no import is needed. Use them after the `deviceready` event:

```javascript
document.addEventListener("deviceready", async () => {
    const powerAuth = new PowerAuth("your-app-instance-id");

    if (!(await powerAuth.isConfigured())) {
        await powerAuth.configure("CONFIGURATION_STRING", "https://your-powerauth-server.com/enrollment-server", false);
    }
});
```

## Documentation

- [Documentation](https://developers.wultra.com/components/react-native-powerauth-mobile-sdk/) (shared with the React Native package)
- [Source code and issues](https://github.com/wultra/react-native-powerauth-mobile-sdk)

## License

All sources are licensed using the Apache 2.0 license.

## Contact

If you need any assistance, drop us a line at [hello@wultra.com](mailto:hello@wultra.com).

### Security Disclosure

If you believe you have identified a security vulnerability with PowerAuth, report it as soon as possible via email to [support@wultra.com](mailto:support@wultra.com). Please do not post it to a public issue tracker.
