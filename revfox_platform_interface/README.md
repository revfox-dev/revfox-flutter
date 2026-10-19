# revfox_platform_interface

This is the platform interface of [`revfox`](https://pub.dev/packages/revfox): the types every platform shares, and `RevFoxPlatform`, the contract each platform implements. Its default, `MethodChannelRevFox`, talks to the native SDKs registered by `revfox_android` and `revfox_ios`.

To add a platform, extend `RevFoxPlatform` (do not implement it, so new methods do not break you) and set `RevFoxPlatform.instance` in your plugin's `registerWith`.

## Usage

Apps depend on [`revfox`](https://pub.dev/packages/revfox) only; it uses this package
automatically. You don't need to add it to your `pubspec.yaml`.
