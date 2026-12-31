# Changelog

## Unreleased

### MINOR 2

- The status line has the cooldowns of Lay on Hands and Divine Intervention, as
  PallyPower's: `codec.Status` writes them and `cooldowns` of the message reads them.

### MINOR 1

- PallyPower's messages (prefix `PLPWR`), written and read, for the classes,
  blessings and auras of WoW: Forever or Classic Era.
- `Send` sends a text once, also when two addons that embed the library send it
  at the same moment.
