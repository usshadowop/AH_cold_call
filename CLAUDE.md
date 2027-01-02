# Notes for Claude sessions

**The rules shared by every addon repository are kept once, in `CLAUDE.md` of `usshadowop/wow_addon_notes`, section
"Rules for every addon repository" (S27):** latest code first, start at `ADDON-MAP.md` and read by need (S26), Forever
is not Classic, never the whisper sound, the Pause switch, ask before altering a feature (S22), commit locally and
push rarely with a Drive copy after each addon commit (S24), versions and changelog, tests. They apply here in full.
If that file is not in the chat, read that section first. This file holds only what is particular to AH Cold Call.

Names for those rules: `<Addon>` is `AHColdCall` (`AHColdCall/AHColdCall.toc`), `<repo>` is `AH_cold_call`, the slash command is
`/coldcall`, the Drive folder is `G:\My Drive\Wow Add Ons\AHColdCall`.

**Notes read up to: S15 (2026-12-17).** S34 (show and hide columns, 2027-01-01) is built too (0.6.0); S16 to S33 have not been gone through here. S13 (Pause) is built here (0.4.0). S14 (layouts) does not apply: one window.

## Particular to this repository

- **The addon never sends a mail by itself.** It fills in the Send Mail tab; the player reads it and presses Send.
- `docs/CODE-OVERVIEW.md` maps the code. The fake client (`tests/wow_stub.lua`) was written for this addon; Item
  Sniper's is the bigger model. `tests/pause_tests.lua` fails when a handler is not guarded.
