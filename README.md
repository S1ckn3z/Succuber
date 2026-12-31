# Succuber

![Your taxi has horns](https://i.imgur.com/L30siGn.png)

An addon for World of Warcraft Forever. Book Warlock summons, Mage portals, food and water or lockpicking like a taxi: clear fares, one queue, no VIPs.

- **Install:** get it from [CurseForge](https://www.curseforge.com/wow/addons/succuber). The `Succuber` folder here also contains a developer log that the release leaves out.
- **Open:** `/suc` or the taxi cap on the minimap.
- **Found a bug?** Type `/suc report`, copy the text and [open an issue](https://github.com/S1ckn3z/Succuber/issues/new/choose) or leave a comment on CurseForge.
- **Want to help?** See [CONTRIBUTING.md](CONTRIBUTING.md).
- **What changed:** see [CHANGELOG.md](CHANGELOG.md).

Languages: English, German, Spanish, French and Korean.

![Pick a fare. Get picked up.](https://i.imgur.com/CKGzm4X.png)

## For riders

- See every driver, their price and their queue, and pick one.
- If a driver declines or does not answer, the next one is asked, never above your price limit.
- You see each step, and you pay after you arrive.
- `/suc sos` calls the cheapest ride back to your last destination.

![One button, next step](https://i.imgur.com/sa1NdUN.png)

## For Warlocks

- One floating button for the next step: invite, summon, trade, accept, remove.
- A fair queue, helper shares, and a Soul Shard reserve that pauses the taxi by itself.
- No whisper goes out without your click.

![Portals, food and locks](https://i.imgur.com/wfyszoq.png)

## For Mages and Rogues

Offer portals, food and water or lockpicking at your own price. Customers see where to meet you.

![No VIPs. No paid spots.](https://i.imgur.com/dxlfHey.png)

## No VIPs, and you can check it

The whole order in which drivers are shown sits in one short file: [Rank.lua](Succuber/Rank.lua). No name lists, no badges, no codes, no paid spots.

## Works with Wuber

Succuber connects to the Wuber network for summons, so riders and drivers of both addons can find each other. It is an independent project, not affiliated with Wuber or its author.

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
2. Push a matching tag, for example `v1.0.1`. GitHub checks the addon, builds the package, uploads it to CurseForge and adds a GitHub release.

## License

All rights reserved, see [LICENSE](LICENSE). The Saira Condensed font is under the SIL Open Font License 1.1.

Banner and artwork made with AI. The other pictures are rendered previews.
