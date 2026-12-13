# Code overview

| File | What it does |
|---|---|
| `AHColdCall/Core.lua` | The `AHColdCall` global, saved data and defaults, events (`CC.On`), money text and parsing, the offer price, the mail text, seller grouping, the slash command. |
| `AHColdCall/Scan.lua` | The **Cold call list** button on `AuctionHouseFrame.ItemBuyFrame` and `.CommoditiesBuyFrame`, reading their rows into a list (asking for more pages through the throttle gate), and the `/coldcall deep` whole-house scan. |
| `AHColdCall/MailPanel.lua` | The panel beside the mailbox: list picker, offer settings, message, seller rows with **Mail**, and marking a seller once `SendMail` to them is followed by `MAIL_SEND_SUCCESS`. |
| `tests/` | `python3 tests/run.py`: a small fake client (`wow_stub.lua`) and the checks. |

## Saved data (`AHColdCallDB`)

- `lists[key]`: one per item (`itemID:itemLevel:itemSuffix`): `itemID`, `itemName`, `isCommodity`, `scannedAt`,
  `realm`, `source` (`page` or `deep`), `unknownRows`, and `rows` (`seller`, `quantity`, `unitPrice` in copper,
  `timeLeft` text, `auctionID`, `shared`).
- `order`: list keys, newest first, at most 30.
- `contacted["seller|itemID"]`: when the mail went out.
- `priceMode` (`percent` / `fixed`), `percentOff`, `fixedPrice` (copper per unit), `template`, `subject`,
  `skipContacted`.

## Main flows

1. Click **Cold call list** -> `CC.StartScan` reads the open page's rows; if the server holds more pages it asks
   for them every 0.25 s tick while the gate is open, then `Finish` saves the list.
2. `MAIL_SHOW` opens the panel when there is a list. **Mail** -> `CC.ComposeMail` switches to the Send Mail tab and
   fills the three boxes. A hook on `SendMail` notes the recipient; `MAIL_SEND_SUCCESS` marks them contacted.
