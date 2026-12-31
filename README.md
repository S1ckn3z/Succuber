# Succuber

An addon for World of Warcraft Forever. Book Warlock summons, Mage portals, food and water or lockpicking like a taxi: clear fares, one queue, no VIPs.

- **Install:** get it from CurseForge. The `Succuber` folder here also contains a developer log that the release leaves out.
- **Open:** `/suc` or the taxi cap on the minimap.
- **Found a bug?** Type `/suc report`, copy the text and post it as a comment on CurseForge.
- **What changed:** see [CHANGELOG.md](CHANGELOG.md).

Languages: English, German, Spanish, French and Korean.

Succuber works with the Wuber network for summons. It is an independent project, not affiliated with Wuber or its author.

## No VIPs, and you can check it

The whole order in which drivers are shown sits in one short file: [Rank.lua](Succuber/Rank.lua). No name lists, no badges, no codes, no paid spots.

## Repository

| Folder | Content |
| --- | --- |
| `Succuber/` | The addon |
| `tests/` | The whole addon running in a simulated game with several players |
| `tools/` | Texts, places, sounds, checks, package |

### Build and check

You need Python with Pillow, `luacheck`, and Lua 5.1 at `.tools/lua5.1.exe` (or set `LUA`).

```sh
sh tools/check.sh         # lint, tests, and text widths in all languages
python tools/release.py   # builds dist/Succuber-<version>.zip
```

Every push runs the same tests on GitHub, plus two checks against the WoW Forever API: [wowlua-ls](https://github.com/TradeSkillMaster/wowlua-ls) and `tools/apicheck.py`. Only the text widths are checked locally.

### Release

1. Raise the version in `Succuber/Core.lua` and `Succuber/Succuber.toc`, and add a section to `CHANGELOG.md`.
2. Push a matching tag, for example `v1.0.1`. GitHub checks the addon, builds the package and uploads it to CurseForge.

## License

All rights reserved, see [LICENSE](LICENSE). The Saira Condensed font is under the SIL Open Font License 1.1.
