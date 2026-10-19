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
