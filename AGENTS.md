# Documentation

This SDK is documented on the RevFox docs site, in the sibling `../revfox-landing` checkout: `docs-flutter.html`, published at https://revfox.dev/docs-flutter.html. The README covers the same ground in brief.

When you change the Dart API in `revfox/lib` and `revfox_platform_interface/lib`, or how the SDK behaves (configuration, defaults, purchase flow, identity, restore, attributes, errors, privacy), update `docs-flutter.html` and the README in the same change. If the change alters what the SDK sends to the backend, also update `docs-sdk-protocol.html` there and `docs/sdk-events/README.md` in `../revfox`.

Document what the code does now, checked against the code. The site's own rules are in `../revfox-landing/AGENTS.md`.
