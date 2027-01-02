# Code overview

| File | What it does |
|---|---|
| `AHColdCall/Core.lua` | The `AHColdCall` global, saved data and defaults, events (`CC.On`), money text and parsing, the offer price, the mail text, seller grouping, the slash command. |
| `AHColdCall/Pause.lua` | The off switch (`CC.paused`, `CC.SetPaused`, `CC.PAUSE_OK`, `/coldcall pause`): the event dispatcher in Core, the scan button, the deep scan's ticks, the `SendMail` hook and the panel read it first. Pausing calls `CC.Stop` and hides the panel; resuming shows it again. |
| `AHColdCall/Columns.lua` | Show and hide the columns of the list (S34, 0.6.0); choices in `AHColdCallDB.columns`. A copy of `templates/Columns.lua` in `wow_addon_notes`: change it there, then copy. `tests/columns_tests.lua` hides and shows every one. |
| `AHColdCall/Options.lua` | The settings, built once from `CC.OPTIONS` for both the addon's settings window (`AHColdCallSettingsFrame`, the cog on the panel, `/coldcall settings`) and the canvas page under Options > AddOns. Every option has a "?" tooltip. |
| `AHColdCall/Scan.lua` | The **Cold call list** button on `AuctionHouseFrame.ItemBuyFrame` and `.CommoditiesBuyFrame`, reading their rows into a list (asking for more pages through the throttle gate), and the `/coldcall deep` whole-house scan. |
| `AHColdCall/Tracker.lua` | The record of offers sent (`outreach`): `CC.RecordSent`, status from later lists (`CheckListAgainstOutreach`, called by `SaveList`), the inbox (`ScanInbox` on `MAIL_SHOW` / `MAIL_INBOX_UPDATE`) and whispers. |
| `AHColdCall/MailPanel.lua` | The **Open Cold Call** button on `MailFrame` (`AHColdCallMailButton`) and the panel beside the mailbox: list picker, offer settings, message, seller rows with **Mail**, and marking a seller once `SendMail` to them is followed by `MAIL_SEND_SUCCESS`. |
| `tests/` | `python3 tests/run.py`: a small fake client (`wow_stub.lua`) and the checks. `pause_tests.lua` fails when a handler, hook or binding lacks the `CC.paused` guard or a `pause-exempt` comment. |

## Saved data (`AHColdCallDB`)

- `lists[key]`: one per item (`itemID:itemLevel:itemSuffix`): `itemID`, `itemName`, `isCommodity`, `scannedAt`,
  `realm`, `source` (`page` or `deep`), `complete`, `unknownRows`, and `rows` (`seller`, `quantity`, `unitPrice` in copper,
  `timeLeft` text, `auctionID`, `shared`).
  A row carried over from an earlier list of the item, for a seller no longer listed, has `gone` and `goneAt`.
- `order`: list keys, newest first, at most 30.
- `contacted["seller|itemID"]`: when the mail went out.
- `outreach[]`: offers sent, oldest first: `seller`, `itemID`, `itemName`, `offer`, `listed`, `quantity`,
  `subject`, `sentAt`, `lastSeenAt`, `lastTimeLeft`, and when known `goneAt`, `replyAt`/`replySubject`,
  `codAt`/`codAmount`, `whisperAt`/`whisperText`.
- `priceMode` (`percent` / `fixed`), `percentOff`, `fixedPrice` (copper per unit), `template`, `goneTemplate`, `subject`,
  `skipContacted`, `paused`.

## Main flows

1. Click **Cold call list** -> `CC.StartScan` reads the open page's rows; if the server holds more pages it asks
   for them every 0.25 s tick while the gate is open, then `Finish` saves the list.
2. `MAIL_SHOW` opens the panel when there is a list; the **Open Cold Call** button opens and closes it at any time. **Mail** -> `CC.ComposeMail` switches to the Send Mail tab and
   fills the three boxes. A hook on `SendMail` notes the recipient; `MAIL_SEND_SUCCESS` records the offer (`CC.RecordSent`).
3. `SaveList` first carries over the old list's sellers missing from the new one (`CarryOver`): marked `gone` when
   the new list is complete, as they were otherwise. `CC.Sellers` lists gone sellers last; `BuildMail` uses
   `goneTemplate` for them.
4. Every saved list is checked against the offers of its item: a seller seen gets `lastSeenAt`; one missing from a
   complete list (every page, every row named) gets `goneAt`. The inbox and whispers fill in answers.
5. Pause (`CC.SetPaused(true)`): `CC.Stop` drops the scan and deep scan, the panel hides, and `CC.On` lets only
   `PAUSE_OK` events (loading, saving, the "closed" events) through until `SetPaused(false)`.
