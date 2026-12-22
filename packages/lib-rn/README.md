# PowerAuth Mobile SDK for React Native

`react-native-powerauth-mobile-sdk` connects React Native apps on Android and iOS to the [PowerAuth](https://www.wultra.com/mobile-security-suite) service. It wraps the native PowerAuth SDKs and provides device activation, request authentication, biometry, and end-to-end encryption.

Using Apache Cordova? Install [`cordova-powerauth-mobile-sdk`](https://www.npmjs.com/package/cordova-powerauth-mobile-sdk) instead.

## Installation

```sh
npm i react-native-powerauth-mobile-sdk --save
```

iOS requires additional setup. See **Installation** in the [documentation](https://developers.wultra.com/components/react-native-powerauth-mobile-sdk/) for the steps and the supported platform versions.

## Usage

```typescript
import { PowerAuth } from 'react-native-powerauth-mobile-sdk';

const powerAuth = new PowerAuth("your-app-instance-id");

if (!(await powerAuth.isConfigured())) {
    await powerAuth.configure("CONFIGURATION_STRING", "https://your-powerauth-server.com/enrollment-server", false);
}
```

## Documentation

- [Documentation](https://developers.wultra.com/components/react-native-powerauth-mobile-sdk/)
- [Source code and issues](https://github.com/wultra/react-native-powerauth-mobile-sdk)

## License

All sources are licensed using the Apache 2.0 license.

## Contact

If you need any assistance, drop us a line at [hello@wultra.com](mailto:hello@wultra.com).

### Security Disclosure

If you believe you have identified a security vulnerability with PowerAuth, report it as soon as possible via email to [support@wultra.com](mailto:support@wultra.com). Please do not post it to a public issue tracker.
