# Changelog

## 0.1.1

Build: newest on main (https://github.com/usshadowop/AH_cold_call/archive/refs/heads/main.zip)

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
