# Accessing the Native PowerAuthSDK

<!-- begin box warning -->
__This feature is not available for Cordova.__
<!-- end -->

If you need to access the native PowerAuthSDK object (created in the JS/TS code) from Swift or Kotlin/Java, you can use the following snippets.

<!-- begin box info -->
Consider consultation with our technical support when accessing the native object. This technique should be used rarely and only for limited purposes as it might lead to unexpected behavior.
<!-- end -->

## iOS

To access the native `PowerAuthSDK` object on iOS, call the `liftPowerAuthSdk` function in your native module. Declare the `moduleRegistry` property, and React Native will set it for you.

```swift
import PowerAuth2
import React
import ReactNativePowerauthMobileSdk

@objc(MyModule)
final class MyModule: NSObject {

    // Injected by React Native.
    @objc weak var moduleRegistry: RCTModuleRegistry?

    @objc func doSomething() {
        guard let sdk = liftPowerAuthSdk("myPowerauthInstance", moduleRegistry) else {
            return // The instance is not configured
        }
        // Do something with the native instance
    }
}
```

The function is available only in Swift. If your native module is written in Objective-C, add a Swift class to your project that calls it.

## Android

To access the native `PowerAuthSDK` object on Android, use the `PowerAuthUtils.liftPowerAuthSdk` helper method.

```java
import com.wultra.android.powerauth.reactnative.PowerAuthUtils;
import io.getlime.security.powerauth.sdk.PowerAuthSDK;

// The `reactNativeContext` (of type ReactContext) availability depends on the place, where you're trying to access the PowerAuthSDK object.
// For example, you can pass it when creating our package when implementing `ReactPackage` interface.
PowerAuthSDK sdk = PowerAuthUtils.liftPowerAuthSdk("test", reactNativeContext);
if (sdk != null) {
    // Do something with the native instance
}
```

## Read Next

- [Additional Utilities](Additional-Utilities.md)
