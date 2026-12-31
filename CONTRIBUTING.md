# Contributing

Bug reports, ideas and translation corrections are welcome as [issues](https://github.com/S1ckn3z/Succuber/issues/new/choose).

Please open an issue before you write code, so nobody works on something that does not fit. For a pull request:

- Texts live in `tools/locale.txt`. Run `python -I tools/locale.py` afterwards and never edit `Succuber/Locales` by hand.
- Run `sh tools/check.sh`. New behavior needs a test in `tests/addon_test.lua`.
- Write everything yourself. Do not copy code, data or art from other addons.
- The order of drivers stays fair: no name lists, badges, codes or paid spots.

Succuber is not open source, see [LICENSE](LICENSE). By opening a pull request you agree that your change may be used and published as part of Succuber.
