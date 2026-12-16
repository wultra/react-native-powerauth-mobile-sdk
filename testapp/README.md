# React Native testapp

Create `testapp/.env` from [`.env-example`](.env-example), fill in your server
settings, and set `TESTAPP_MODE=manual`.

Run from the repository root:

```sh
yarn install --immutable
yarn build:rn
yarn e2e:infra:build

# Launch the app and Metro:
yarn runReactIos
# Or:
yarn runReactAndroid
```

Metro picks up changes to `.env`. Reload the app to restart it with the new settings.

After upgrading React Native, run `yarn workspace testapp spm` to refresh the iOS frameworks. The first iOS run on a fresh checkout downloads them automatically. If switching from the CocoaPods testapp, move the old `testapp/ios/testapp.xcworkspace` and `testapp/ios/build/generated` directories aside first. The CLI can otherwise select the old workspace or reuse stale headers.

## Tests

Open **Automatic & Interactive Tests** in the app, or run:

```sh
yarn e2e:local:rn
```

For CLI runs, unset `TESTAPP_MODE` and configure `TEST_COLLECTOR_URL`.
See [E2E setup](../E2E-Tests.md) or the [Cordova testapp](../testapp-cordova/README.md).
