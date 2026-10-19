# RevFox for Flutter

Open-source in-app purchases and subscriptions for Flutter, backed by a RevFox backend you run
yourself. **Using it in an app? See [`revfox`](revfox/README.md).**

This repository is a [federated plugin](https://docs.flutter.dev/packages-and-plugins/developing-packages#federated-plugins),
laid out like Flutter's own plugins:

| Package | What it is |
|---|---|
| [`revfox`](revfox/) | The package apps depend on: the `RevFox` API. Pulls in the right platform package itself. |
| [`revfox_platform_interface`](revfox_platform_interface/) | The shared types and `RevFoxPlatform`, the contract each platform implements, with its method channel default. |
| [`revfox_android`](revfox_android/) | The Android implementation, wrapping [revfox-android](https://github.com/RevenueFox/revfox-android) (Play Billing). |
| [`revfox_ios`](revfox_ios/) | The iOS implementation, wrapping [revfox-ios](https://github.com/RevenueFox/revfox-ios) (StoreKit 2). |

The example app is in [`revfox/example`](revfox/example/). Each package has a
`pubspec_overrides.yaml` that points at its siblings here, so changes across packages build
together without publishing.

```sh
cd revfox && flutter test
cd revfox_platform_interface && flutter test
```

## License

MIT, copyright (c) 2026 The RevFox Authors, listed in [AUTHORS](AUTHORS). See [LICENSE](LICENSE).

Contributions are welcome under the MIT license; see [CONTRIBUTING.md](CONTRIBUTING.md).
