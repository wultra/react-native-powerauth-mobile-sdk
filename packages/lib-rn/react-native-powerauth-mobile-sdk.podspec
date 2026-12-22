# React Native integrates this package on iOS with Swift Package Manager only (see
# Package.swift). This podspec must still ship: the React Native Community CLI
# detects a library's iOS code only through its podspec, including for apps that
# use Swift Package Manager. CocoaPods never needs to evaluate it, so refuse
# installation with a pointer to the migration guide.
error = defined?(Pod::Informative) ? Pod::Informative : RuntimeError
raise error, <<~MESSAGE
  react-native-powerauth-mobile-sdk no longer supports CocoaPods.
  CocoaPods integration is no longer available due to the fact that the project is in maintenance mode. Please migrate to Swift Package Manager.
  React Native integrates with Swift Package Manager in version 0.88 or later. See the migration guide:
  https://github.com/wultra/react-native-powerauth-mobile-sdk/blob/develop/docs/React-Native-SPM-Migration.md
MESSAGE
