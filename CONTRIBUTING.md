# Contributing

Thanks for helping improve the RevFox Flutter plugin. Bug reports, ideas and pull requests are all welcome.

## License of contributions

By opening a pull request you agree that your contribution is licensed under this repository's
[MIT license](LICENSE), like the rest of the SDK. There is nothing to sign. Contributing on behalf
of an employer? Make sure you are allowed to.

## Making a change

- For anything larger than a small fix, open an issue first so we can agree on the approach.
- Keep pull requests focused on one change, and include tests where it makes sense.
- Check that everything builds and passes before you push:

```bash
for p in revfox revfox_platform_interface revfox_android revfox_ios; do (cd $p && flutter analyze); done
(cd revfox && flutter test) && (cd revfox_platform_interface && flutter test)
```

## Releasing

Each package publishes to pub.dev from GitHub Actions when its tag is pushed:
`revfox_platform_interface-v0.1.1`, `revfox_android-v0.1.1`, `revfox_ios-v0.1.1` and
`revfox-v0.1.1`. Set `version` in the package's `pubspec.yaml` first; the workflow refuses a tag
that doesn't match it. Push the tags in dependency order and let each run finish before the next:

1. `revfox_platform_interface`
2. `revfox_android` and `revfox_ios`
3. `revfox`

```bash
git tag revfox_platform_interface-v0.1.1 && git push origin revfox_platform_interface-v0.1.1
```

The runs build each package against the published versions of the others, not this repository's
copies, so a package whose dependency isn't on pub.dev yet fails before publishing.

There are no secrets: pub.dev trusts the run through GitHub's OIDC token. Set it up once per
package on pub.dev, under the package's **Admin › Automated publishing**: enable publishing from
GitHub Actions for `revfox-dev/revfox-flutter`, with the tag pattern `<package>-v{{version}}`.
pub.dev only automates packages that already exist, so publish each package's first version by
hand with `flutter pub publish`, in the order above.

Each run waits in the `pub.dev` GitHub environment until a required reviewer approves it. The
environment is set up under the repository's **Settings › Environments**, and pub.dev refuses runs
outside it: tick **Require GitHub Actions environment** with the name `pub.dev` on each package's
Admin page.
