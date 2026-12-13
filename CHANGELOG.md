# Changelog

## 0.1.0

Build: newest on main (https://github.com/usshadowop/AH_cold_call/archive/refs/heads/main.zip)

First build.

- **Cold call list** button on the auction house item page (gear, recipes and stackables) saves each listing's
  seller, price per unit, quantity and time left. No extra request when the page already holds every row.
- Mailbox panel: pick a list, set the offer as a percentage off or a fixed price per unit, edit the message, and
  press **Mail** on a seller to fill in Send Mail. Sellers are marked once the game confirms the mail went out.
- `/coldcall deep`: whole-house scan filtered to one item, for when the page gives no seller names.
- **Not tested in game yet.** Watch for: whether seller names arrive on item and stackable rows (chat says how many
  came without one), the button's place beside Back, and whether the Send Mail boxes fill in.
- Saved settings: new (`AHColdCallDB`).
