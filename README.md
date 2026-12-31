# LibPallyPowerSync-1.0

[![CI](https://github.com/Langmans/LibPallyPowerSync-1.0/actions/workflows/ci.yml/badge.svg)](https://github.com/Langmans/LibPallyPowerSync-1.0/actions/workflows/ci.yml)
![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen)
![WoW: Forever](https://img.shields.io/badge/WoW-Forever%20%2816001%29-c79c6e)
![WoW: Classic Era](https://img.shields.io/badge/WoW-Classic%20Era%20%2811509%29-c79c6e)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow)](https://github.com/Langmans/LibPallyPowerSync-1.0/blob/main/LICENSE)

Speaks **PallyPower's** addon messages (prefix `PLPWR`), so an addon can share a
group with PallyPower and everything built on its protocol without rebuilding
the format.

> [!NOTE]
> **Inspiration:** [Lightwork](https://github.com/Langmans/Lightwork), a blessing addon that
> speaks PallyPower. Its protocol code became a library, so other addons can read and send the same.

It does three things:

- writes the messages: what a paladin knows, which aura they hold, whom they bless;
- reads received ones into tables;
- sends them **once**: when two addons that embed it send the same thing at the
  same moment, it goes out a single time.

It knows the format, not who may do what: whether a sender is allowed to change
an assignment is up to the addon.

## Writing and reading

```lua
local Sync = LibStub("LibPallyPowerSync-1.0")
local codec = Sync:NewCodec({ classes = Sync.CLASSES_FOREVER })

Sync:Send(codec.Assign("Bo", "WARRIOR", "might"), "RAID")

-- in CHAT_MSG_ADDON, for prefix Sync.PREFIX
local message = codec.Decode(text)
if message and message.kind == Sync.kinds.assign then
    -- message.name, message.class, message.key
end
```

`NewCodec` takes the client's classes in PallyPower's order (`CLASSES_FOREVER`,
`CLASSES_ERA`) and, if the client has fewer, the blessings and auras it has, as
key → number (all of `BLESSINGS` and `AURAS` without). A key it doesn't have is
never written, and read as nothing. An override for a blessing it lacks is left
out, so it never takes away one that is there.

| Write | Message | Read as (`kind`) |
|---|---|---|
| `Sync.REQ` | `REQ`: tell me what you have | `req` |
| `codec.Self(known, assign)` | `SELF`: what I can bless, and whom | `self`: `known`, `assign` |
| `codec.Auras(known, aura)` | `ASELF`: my auras, and the one held | `auras`: `known`, `aura` |
| `codec.Status(free, symbols, cooldowns)` | `FREEASSIGN`: may others assign me, my Symbols of Kings, my cooldowns | `status`: `free`, `symbols`, `cooldowns` |
| `codec.Assign(name, class, key)` | `ASSIGN`: one cell | `assign`: `name`, `class`, `key` |
| `codec.Row(name, assign)` | `PASSIGN`: a whole row | `passign`: `name`, `assign` |
| — | `MASSIGN`: one blessing for every class | `massign`: `name`, `key` |
| `codec.Overrides(name, list)` | `NASSIGN`: single players, as many texts as it takes | `nassign`: `entries` |
| `codec.Aura(name, aura)` | `AASSIGN`: an aura | `aassign`: `name`, `aura` |
| `Sync.CLEAR` | `CLEAR [SKIP]`: take everything away (`SKIP`: but the auras) | `clear`: `keepAuras` |
| — | `PPLEADER`: who leads the blessings | `leader`: `name` |

`known` is key → `{ rank, talent }`, `assign` class → blessing key, an override
`{ player, class, key }` (and `name`, the paladin, when read).

`cooldowns` is `{ layOnHands = { total, left }, divineIntervention = { total, left } }` in seconds,
both 0 when ready. One that is missing goes out as `n:n`: not learned, or not known.
PallyPower takes them only once after each `SELF`, so send that and `ASELF` first when one changes.

## Sending once

`Sync:Send(text, channel, target)` sends through ChatThrottleLib when it is
loaded, else straight through the game. All addons that embed the library share
one copy, and with it what went out last. The same text about the same thing on
the same channel within a second goes out once; `Send` gives false for the one
it held back. A newer text about the same thing (another blessing for that cell)
always goes.

"The same thing": the message's word, and for `ASSIGN`, `MASSIGN`, `AASSIGN` and
`PASSIGN` also the paladin and class it is about. Nothing waits for the chat:
when Forever keeps addons out of it, holding the text is up to the addon.

## The format

A digit is a blessing: 1 Wisdom, 2 Might, 3 Kings, 4 Salvation, 5 Light,
6 Sanctuary. An aura: 1 Devotion, 2 Retribution, 3 Concentration, 4 Shadow,
5 Frost, 6 Fire, 7 Sanctity. 0 is none in a number, `n` in a row. Classes go
Warrior, Rogue, Priest, Druid, Paladin, Hunter, Mage, Warlock, and ninth Shaman
(Forever) or pets (Classic Era). In `SELF` and `ASELF` each spell is two hex
digits, rank and talent points, `nn` when not known.

| Message | Shape |
|---|---|
| `SELF` | `SELF <rank+talent ×6>@<digit per class>` |
| `ASELF` | `ASELF <rank+talent ×7>@<aura>` |
| `FREEASSIGN` | `FREEASSIGN YES\|NO \| SYMCOUNT <n> \| COOLDOWNS:<total>:<left>:<total>:<left>`, first Lay on Hands, then Divine Intervention |
| `ASSIGN` | `ASSIGN <paladin> <class> <blessing>` |
| `PASSIGN` | `PASSIGN <paladin>@<digit per class>` |
| `MASSIGN` | `MASSIGN <paladin> <blessing>` |
| `NASSIGN` | `NASSIGN <paladin> <class> <player> <blessing>@…`, at most five, a space in a name as `_`, never past 255 bytes |
| `AASSIGN` | `AASSIGN <paladin> <aura>` |

## Embedding

In `.pkgmeta`:

```yaml
externals:
  Libs/LibPallyPowerSync-1.0:
    url: https://github.com/Langmans/LibPallyPowerSync-1.0.git
    tag: 1
```

and include `Libs\LibPallyPowerSync-1.0\lib.xml` after LibStub. The `.toc` also
lets it load on its own, from the AddOns folder. Register the prefix yourself
(`C_ChatInfo.RegisterAddonMessagePrefix(Sync.PREFIX)`).

## Versions

The major version is in the name: a change that breaks the API becomes
`LibPallyPowerSync-2.0`. Within it, `MINOR` (in `LibPallyPowerSync-1.0.lua`) goes
up by one with every new feature, and a release's tag is the MINOR it ships; CI
fails on another.

## Development

busted and luacov on Lua 5.1, StyLua, WoW Lua LS, all through
`lua tests/check.lua` (`tests\setup-lua.ps1` builds the tools on Windows). Line
and type coverage are held at 100%.

## License

MIT, see [LICENSE](https://github.com/Langmans/LibPallyPowerSync-1.0/blob/main/LICENSE).
PallyPower's protocol is PallyPower's; this library holds none of its code.
