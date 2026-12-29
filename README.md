# AH Cold Call

A World of Warcraft: Forever addon (interface 16001). On an auction house item page it saves every listing with its
seller, price, quantity and time left. At a mailbox it lists those sellers with a **Mail** button each, which fills
in the Send Mail tab with an offer:

> Hi, if your Blueprint: Spinning Wheel doesn't sell on the AH I'd be up for buying it from you COD for 18g 2s.

You set the offer as a percentage off each seller's cheapest listing, or as a fixed price per unit. The addon never
sends a mail itself: you read it and press Send.

## Install

Copy the `AHColdCall` folder into `World of Warcraft\_forever_\Interface\AddOns\` (replace an old copy), then
`/reload`.

## Use

1. At the auction house, search for an item and click it, so its page with every listing opens (the screen with
   the **Back** button).
2. Press **Cold call list** beside **Back**. Chat says how many listings and sellers were saved. If the server sent
   the rows in pages, the addon asks for the rest first (one request a page, at most 20).
3. Open a mailbox. The Cold call list panel opens beside it (the **Open Cold Call** button at the bottom right of the
   mail window closes and reopens it):
   - `<` `>` pick which saved list (newest first, up to 30 kept); **Remove** deletes one.
   - **% off listing** or **Fixed price each** sets the offer. A fixed price takes `20`, `20.5`, `20g 50s` or `75s`.
   - **Listed** is the mail text for sellers still listed; **Gone** is the one for sellers whose listing has
     fallen off since an earlier scan (they stay on the list, greyed, marked gone, and can still be mailed).
     Both use the same fields. `{item}`, `{price}`, `{qty}`, `{listed}` and `{seller}` are filled in per seller.
     Clear it to get the default back.
   - One row per seller: units listed, their cheapest price each, your offer each, time left on that listing.
     Hover a row to read the mail it will make.
   - **Mail** switches to Send Mail and fills in the name, subject and text. Press Send yourself.
4. A seller turns green once the game confirms the mail went out, and the button reads **Again**. Right-click a
   row to forget that, or tick **Hide sellers already mailed**.

5. **Sent (n)** on the panel lists every offer sent, with what came of it: **Waiting**, **Gone** (a later list of
   that item no longer has their listing, so it sold or ran out), **Replied** (a mail from them since), **COD in**
   (they sent the item COD) or **Whisper**. Make a new Cold call list of the item to update who is still listed.
   Hover a line for details; **X** removes it.

Slash commands: `/coldcall` (or `/ahcc`) shows the panel anywhere; `/coldcall deep`, `/coldcall reset contacted`,
`/coldcall version`.

## What the game gives, and the limits

- **Seller names.** Forever's auction house rows carry an `owners` list for gear and recipes
  (`ItemSearchResultInfo`) and for stackables (`CommoditySearchResultInfo`) **[doc]**. Blizzard's own item list does
  not show a Seller column, but its row tooltip lists sellers from that field **[source]**. Whether the server
  fills it in for every row on Forever is **not yet checked in the game**. Rows that come without a name are counted
  and reported in chat and on the panel.
- **If no names come through**, `/coldcall deep` at the auction house runs a whole-house scan
  (`C_AuctionHouse.ReplicateItems`), which gives each auction's owner, and keeps only the item on the open page (or
  the last list's item). Its cost and cooldown on Forever are not measured; it may take a while on a big house.
- **Stackables** (cloth, herbs, ore) are grouped by price: one row can belong to several sellers. Each of them is
  listed, marked with `*`, and the units shown are the row's total, not each seller's share.
- **Time left.** Gear and recipe rows give a band (Short, Medium, Long, Very Long). Stackable rows may give none;
  the panel shows `?`.
- **Your own auctions** are left out.
- The mail does not use COD: the seller sets COD when they send the item to you.
