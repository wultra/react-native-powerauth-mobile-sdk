# React Native integrates this package on iOS with Swift Package Manager only (see
# Package.swift). This podspec must still ship: the React Native Community CLI
# detects a library's iOS code only through its podspec, including for apps that
# use Swift Package Manager. CocoaPods never needs to evaluate it, so refuse
# installation with a pointer to the migration guide.
error = defined?(Pod::Informative) ? Pod::Informative : RuntimeError
raise error, <<~MESSAGE
  react-native-powerauth-mobile-sdk no longer supports CocoaPods.
  Integrate React Native with Swift Package Manager instead (React Native 0.88 or later):
  https://github.com/wultra/react-native-powerauth-mobile-sdk/blob/develop/docs/React-Native-SPM-Migration.md
MESSAGE
