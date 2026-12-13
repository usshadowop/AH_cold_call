local CC = AHColdCall
local W = WOWSTUB
local db = CC.DB()

W.items[100] = { name = "Blueprint: Spinning Wheel" }
W.items[200] = { name = "Silk Cloth" }
W.loadAuctionUI()
local ib = AuctionHouseFrame.ItemBuyFrame
local itemBtn = W.findButton(ib, "Cold call list")
check(itemBtn ~= nil, "button on the item page")
check(W.findButton(AuctionHouseFrame.CommoditiesBuyFrame, "Cold call list") ~= nil, "button on the commodity page")

local B = Enum.AuctionHouseTimeLeftBand
W.ah.items[100] = { rows = {
	{ auctionID = 1, owners = { "Grumbo" }, quantity = 1, buyoutAmount = 212000, timeLeft = B.Long },
	-- as the game sends it: four one-item auctions at one price, grouped, one owner each, buyout of one
	{ auctionID = 2, owners = { "Zekka-Otherrealm", "Ann", "Bo", "Cy" }, totalNumberOfOwners = 4, quantity = 4, buyoutAmount = 213999, timeLeft = B.Medium },
	{ auctionID = 3, owners = { "player" }, quantity = 1, buyoutAmount = 214500, timeLeft = B.Long, containsOwnerItem = true },
	{ auctionID = 4, owners = {}, quantity = 1, buyoutAmount = 227290, timeLeft = B.VeryLong },
	{ auctionID = 5, owners = { "Grumbo" }, quantity = 2, buyoutAmount = 227400, timeLeft = B.Short },
	{ auctionID = 6, owners = { "Bidonly" }, quantity = 1, minBid = 150000, timeLeft = B.Short },
} }

W.openItemPage(100, false)
local before = W.ah.requests
itemBtn:Click()
local list = db.lists["100:0:0"]
check(list ~= nil, "list saved under the item key")
eq(W.ah.requests - before, 0, "all rows were there: no request sent")
eq(#list.rows, 7, "own auction and the nameless one left out, grouped row split per owner")
eq(list.unknownRows, 1, "nameless row counted")
eq(list.itemName, "Blueprint: Spinning Wheel", "item name")
eq(list.rows[2].unitPrice, 213999, "grouped row: buyout is the price of one, not divided")
eq(list.rows[2].quantity, 1, "grouped row: one each for four owners")
eq(list.rows[2].shared, nil, "grouped row split evenly is not shared")
eq(list.rows[6].unitPrice, 227400, "two from one seller: price of one")
eq(list.rows[6].quantity, 2, "two from one seller")
eq(list.rows[3].timeLeft, "Medium", "time left band as text")
eq(list.rows[7].unitPrice, 150000, "no buyout: the minimum bid")
eq(db.order[1], "100:0:0", "newest list first")
check(W.printed[#W.printed]:find("7 listings from 6 sellers") ~= nil, "summary printed: " .. W.printed[#W.printed])

-- paging: the server hands out two rows at a time
W.items[101] = { name = "Pattern: Thing" }
local rows = {}
for i = 1, 5 do rows[i] = { auctionID = 10 + i, owners = { "S" .. i }, quantity = 1, buyoutAmount = 1000 * i, timeLeft = B.Long } end
W.ah.items[101] = { rows = rows, pageSize = 2 }
W.openItemPage(101, false)
before = W.ah.requests
itemBtn:Click()
check(CC.IsScanning(), "scan waits for more pages")
eq(itemBtn.enabled, false, "button off while reading")
W.run(5)
check(not CC.IsScanning(), "scan finished")
eq(W.ah.requests - before, 2, "two more pages asked for")
eq(#db.lists["101:0:0"].rows, 5, "every page read")
eq(itemBtn.enabled, true, "button back on")

-- waits for the throttle gate
W.items[102] = { name = "Formula: Other" }
W.ah.items[102] = { rows = { rows[1], rows[2], rows[3] }, pageSize = 1 }
W.ah.ready = false
W.openItemPage(102, false)
before = W.ah.requests
itemBtn:Click()
W.run(2)
eq(W.ah.requests - before, 0, "no request while the gate is closed")
W.ah.ready = true
W.run(5)
eq(#db.lists["102:0:0"].rows, 3, "read after the gate opened")

-- commodities: shared price rows, no time left
W.ah.commodities[200] = { rows = {
	{ auctionID = 20, itemID = 200, owners = { "Ann", "Bob" }, totalNumberOfOwners = 2, quantity = 40, unitPrice = 900, numOwnerItems = 0 },
	{ auctionID = 21, itemID = 200, owners = { "Cat" }, totalNumberOfOwners = 1, quantity = 20, unitPrice = 950, timeLeftSeconds = 7200, numOwnerItems = 0 },
	{ auctionID = 22, itemID = 200, owners = { "player", "Dan" }, totalNumberOfOwners = 2, quantity = 10, unitPrice = 1000, numOwnerItems = 5, containsOwnerItem = true },
} }
W.openItemPage(200, true)
W.findButton(AuctionHouseFrame.CommoditiesBuyFrame, "Cold call list"):Click()
local cl = db.lists["200:0:0"]
check(cl and cl.isCommodity, "commodity list saved")
eq(#cl.rows, 4, "one row per named seller")
eq(cl.rows[1].shared, true, "shared row marked")
eq(cl.rows[3].timeLeft, "2h", "seconds shown as hours")
eq(cl.rows[1].timeLeft, nil, "no time left when the server gives none")
eq(cl.rows[4].seller, "Dan", "you are left out of a shared row")
eq(cl.rows[4].shared, true, "row shared with you is marked shared")

-- no page open
AuctionHouseFrame.ItemBuyFrame.shown = false
AuctionHouseFrame.CommoditiesBuyFrame.shown = false
local n = #W.printed
CC.StartScan()
check(W.printed[n + 1]:find("open an item's page") ~= nil, "asks for an item page")

-- deep scan
W.openItemPage(100, false)
W.ah.replicate = {
	{ itemID = 100, count = 1, buyout = 210000, owner = "Deepa", band = B.Long },
	{ itemID = 999, count = 1, buyout = 5, owner = "Other" },
	{ itemID = 100, count = 2, buyout = 0, minBid = 300000, owner = "Deepb", band = B.Short },
}
CC.DeepScan()
eq(W.ah.replicateCalls, 1, "whole-house scan asked for")
W.run(5)
local dl = db.lists["100:0:0"]
eq(dl.source, "deep", "deep list replaced the page list")
local liveRows = {}
for _, r in ipairs(dl.rows) do if not r.gone then liveRows[#liveRows + 1] = r end end
eq(#liveRows, 2, "only the item's auctions kept")
eq(#dl.rows - #liveRows, 7, "the page list's sellers kept, marked gone (deep scan is complete)")
eq(liveRows[2].unitPrice, 150000, "bid-only stack priced per unit")
eq(liveRows[1].timeLeft, "Long", "band from the replicate list")
