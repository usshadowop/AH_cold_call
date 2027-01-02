# Changelog

## 0.6.0

Build: newest on main (https://github.com/usshadowop/AH_cold_call/archive/refs/heads/main.zip)

- **Show and hide the columns of the list** (you asked, 1 January; the standard is S34). Click the three small yellow bars
  left of the headings, or right-click a heading: a menu opens with a tick per column, and "Show all columns". The room of
  a hidden column goes to the seller's name, which always shows. The sellers list and Offers sent each keep their own
  choice. `/coldcall columns` says what is hidden, `/coldcall columns reset` shows everything.
- Under Offers sent, a long item name now ends where the offer begins; it was drawn over it before.

Nothing is hidden to start with. Saved settings: one new table (`columns`). Tested in the fake client, not in the game.

## 0.5.0

Build: b3e02f9, https://github.com/usshadowop/AH_cold_call/archive/b3e02f93abaf3741416439cee57c0e6252f33659.zip

- **Open Cold Call button on the mailbox.** At the bottom right of the mail window, beside the Inbox and Send Mail
  tabs, on both of them. A click opens the cold call list, also when no list is saved yet; a second click closes it.
  While the addon is paused it opens the settings instead, where Pause is.

The list still opens by itself at a mailbox when you have a saved list. Saved settings unchanged. Not tested in game:
check that the button sits clear of the tabs. It belongs to the game's own mail window, so it does not show while
another addon's mail window replaces that one.

## 0.4.1

Build: https://github.com/usshadowop/AH_cold_call/archive/babbb8ad210c028d542e9df825d668e9604a1144.zip

Three fixes from the efficiency and sanity pass over every addon (22 Dec 2026). Nothing a feature does changes;
saved settings unchanged.

- **A deep scan that gets no auctions saves nothing.** When the game handed over 0 auctions (the house closed during
  the 2 s settle, say), the scan still saved an empty list as complete, and every seller of that item from earlier
  scans was marked gone. Now it says so and keeps the old list. Closing the auction house also stops a deep scan.
- **No Lua error from Pause or Stop during a deep scan's 2 s settle.** The read that followed indexed a scan that
  was gone.
- **A page is not asked for twice.** Any item's result event, Item Sniper's scan answers included (one every
  0.65 s), ended the wait for a page, so the next tick asked for the same page again while it was on its way: up to
  4 extra requests a second from the budget shared with Item Sniper's purchases. Only this item's own events end
  the wait now.

Not tested in game. Also found, not changed ([unverified] on Forever): the deep scan reads `GetReplicateItemInfo`
from 1 to the count; the general API counts from 0, which would skip the first auction and read nothing at the
last index. Check one deep scan against a known seller count before changing it.

## 0.4.0

Build: https://github.com/usshadowop/AH_cold_call/archive/eb0d94442be474474697b48f3134c1012ac1d5f7.zip

A Pause switch, so you can turn the addon off and on without the AddOns list or a /reload.

- **Pause AH Cold Call** is the first box in the new settings. Ticked, nothing runs: the Cold call list button
  does nothing, no list is read, the mailbox panel stays shut and does not pop up at a mailbox, and a mail sent
  while paused is not counted as an offer. A list being read or a deep scan stops at once, unsaved. Unticking it
  brings back the panel if it was open.
- `/coldcall pause` toggles it (`/coldcall pause on` / `off` too). While paused, every other command answers one
  line saying how to resume, and a bare `/coldcall` opens the settings instead of the panel.
- **Settings in two places**: a yellow cog beside the X on the mailbox panel opens the addon's settings window
  (version at its top), and the same options are under Options > AddOns > AH Cold Call. Each option has a "?"
  with a tooltip. `/coldcall settings` opens the window too.
- Pause is saved, so a paused addon stays paused over a /reload and says so in chat at login.
- Saved settings: one new setting (`paused`, off by default). Nothing else changed.
- Not tested in game: the whole feature is from the test suite only. Watch for the cog and the "?" icons drawing,
  and the Options > AddOns page appearing.

## 0.3.0

Build: https://github.com/usshadowop/AH_cold_call/archive/9dd7d88.zip

Sellers whose listings fall off stay on the list.

- A new Cold call list of an item keeps every seller from the earlier list who is no longer listed, marked
  **gone** (grey name, "gone" in the Left column, listed after the others). You can still mail them.
- They get their own message, set in the new **Gone** box under the first one (now labelled **Listed**):
  "Hi, if you don't want to re-list your {item}, I'd be up for buying it from you COD for {price}." The price is
  worked from their old listing.
- A seller who lists again is back to normal.
- Only a list that got every page and every seller name marks anyone gone; otherwise the earlier sellers are kept
  as they were.
- Chat says how many earlier sellers are no longer listed after each scan.
- Saved settings: one new setting (`goneTemplate`). Lists made before keep working.

## 0.2.0

Build: https://github.com/usshadowop/AH_cold_call/archive/7632ad2.zip

Keeps track of every offer you send.

- Each mail the game confirms as sent is recorded: seller, item, your offer, their price, when.
- **Sent (n)** on the mailbox panel shows them all, newest first, with a status:
  - **Waiting**: no news yet.
  - **Gone**: a later Cold call list of that item no longer has their listing (sold or ran out; the game does not
    say which). Only a list that got every page and every seller name can say this. Scan the item again to update it.
  - **Replied**: a mail from them arrived after your offer.
  - **COD in**: they sent the item COD (it is in your inbox).
  - **Whisper**: they whispered you.
  Hover a line for the details (their mail's subject, the whisper, the COD amount). **X** removes a line.
- Hovering a seller you mailed in the seller list also shows that status.
- Watch for: when a mail arrived is worked out from its days left (30 days for mail, 3 for COD), not checked on
  Forever, so a reply could be missed or an old mail taken for one. Tell me if you see that.
- Saved settings: one new table (`outreach`). Older builds ignore it.

## 0.1.1

Build: https://github.com/usshadowop/AH_cold_call/archive/24541c3.zip

Fixes wrong prices and quantities for gear and recipes (seen in game on Blueprint: Spinning Wheel).

- A row on the item page is one price with several pieces listed at it. The price shown is for **one** piece. 0.1.0
  divided it by the number of pieces, so 21g 45s with 4 listed came out as 5g 36s 25c each, and the offers were
  far too low. Now the listed price and the offer use the price of one piece.
- When a row's pieces belong to several sellers (4 pieces, 4 sellers), each seller now shows their own share
  (1 each, no `*`) instead of the row's whole quantity.
- Stackables (cloth, herbs) are unchanged.
- Saved settings: unchanged. Lists made with 0.1.0 still hold the wrong prices: make them again.

## 0.1.0

Build: https://github.com/usshadowop/AH_cold_call/archive/f1eea294313e4c912d1d6f5118f000f30632a4b5.zip

First build.

- **Cold call list** button on the auction house item page (gear, recipes and stackables) saves each listing's
  seller, price per unit, quantity and time left. No extra request when the page already holds every row.
- Mailbox panel: pick a list, set the offer as a percentage off or a fixed price per unit, edit the message, and
  press **Mail** on a seller to fill in Send Mail. Sellers are marked once the game confirms the mail went out.
- `/coldcall deep`: whole-house scan filtered to one item, for when the page gives no seller names.
- **Not tested in game yet.** Watch for: whether seller names arrive on item and stackable rows (chat says how many
  came without one), the button's place beside Back, and whether the Send Mail boxes fill in.
- Saved settings: new (`AHColdCallDB`).
