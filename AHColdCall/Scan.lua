-- AH Cold Call: the "Cold call list" button on the auction house item page, and reading its rows into a list.
--
-- The item page (Blizzard's ItemBuyFrame for gear and recipes, CommoditiesBuyFrame for stackables) has already
-- asked the server for the item's rows, so reading them costs no request. Only when the server sent part of the
-- rows does the scan ask for more pages (RequestMore*SearchResults, one throttled request each, as Blizzard's own
-- list does when it is scrolled down).
local CC = AHColdCall

local MAX_PAGES = 20         -- most "more rows" requests one scan sends
local PAGE_WAIT = 3          -- seconds to wait for one page before asking again
local SCAN_TIMEOUT = 20      -- seconds before a scan saves what it has

local function TimeLeftText(band)
	local E = Enum and Enum.AuctionHouseTimeLeftBand
	if not E or band == nil then return nil end
	if band == E.Short then return TIME_LEFT_SHORT or "Short"
	elseif band == E.Medium then return TIME_LEFT_MEDIUM or "Medium"
	elseif band == E.Long then return TIME_LEFT_LONG or "Long"
	elseif band == E.VeryLong then return TIME_LEFT_VERY_LONG or "Very Long"
	end
	return nil
end
CC.TimeLeftText = TimeLeftText

local function SecondsText(sec)
	if not sec then return nil end
	if sec >= 3600 then return string.format("%dh", math.floor(sec / 3600)) end
	return string.format("%dm", math.max(1, math.floor(sec / 60)))
end

local function IsSecret(v) return issecretvalue and issecretvalue(v) end

-- Adds one result row to list.rows: one row per named seller other than you.
-- perOwner: the row groups identical auctions, one per owner (gear and recipe rows do this [game]), so each seller
-- gets an even share of the quantity. Otherwise (stackable rows) the split is unknown and the row is marked shared.
local function AddRows(list, owners, quantity, unitPrice, timeLeft, auctionID, containsOwnerItem, perOwner, totalOwners)
	if IsSecret(unitPrice) or IsSecret(quantity) then return end
	local named, mine = {}, containsOwnerItem
	for _, name in ipairs(owners or {}) do
		if name == "player" then
			mine = true
		elseif name and name ~= "" and not IsSecret(name) then
			named[#named + 1] = name
		end
	end
	if #named == 0 then
		-- Your own auction is skipped; any other row without a name is counted, so the limit shows.
		if not mine then list.unknownRows = list.unknownRows + 1 end
		return
	end
	local numOwners = math.max(#(owners or {}), tonumber(totalOwners) or 0)
	local shared = #named > 1 or numOwners > #named
	local each = quantity
	if perOwner and numOwners > 1 and quantity and quantity % numOwners == 0 then
		each = quantity / numOwners
		shared = false
	end
	for _, name in ipairs(named) do
		list.rows[#list.rows + 1] = {
			seller = name,
			quantity = each,
			unitPrice = unitPrice,
			timeLeft = timeLeft,
			auctionID = auctionID,
			shared = shared or nil, -- several sellers share this row; its quantity is theirs together
		}
	end
end

local function NewList(itemKey, isCommodity)
	local itemID = itemKey.itemID
	local name, link
	local keyInfo = C_AuctionHouse.GetItemKeyInfo and C_AuctionHouse.GetItemKeyInfo(itemKey)
	if keyInfo then name = keyInfo.itemName end
	if C_Item and C_Item.GetItemInfo then
		local n, l = C_Item.GetItemInfo(itemID)
		name = name or n
		link = l
	end
	return {
		key = CC.ListKey(itemKey),
		itemID = itemID,
		itemLevel = itemKey.itemLevel,
		itemSuffix = itemKey.itemSuffix,
		itemName = name or ("item " .. itemID),
		itemLink = link,
		isCommodity = isCommodity,
		scannedAt = time(),
		realm = GetRealmName and GetRealmName() or nil,
		rows = {},
		unknownRows = 0,
		source = "page",
	}
end

local function ReadRows(scan)
	local list = NewList(scan.itemKey, scan.isCommodity)
	if scan.isCommodity then
		local id = scan.itemKey.itemID
		local n = C_AuctionHouse.GetNumCommoditySearchResults(id) or 0
		for i = 1, n do
			local r = C_AuctionHouse.GetCommoditySearchResultInfo(id, i)
			if r then
				AddRows(list, r.owners, r.quantity, r.unitPrice, SecondsText(r.timeLeftSeconds), r.auctionID,
					r.containsOwnerItem and (r.numOwnerItems or 0) >= (r.quantity or 0))
			end
		end
	else
		local key = scan.itemKey
		local n = C_AuctionHouse.GetNumItemSearchResults(key) or 0
		for i = 1, n do
			local r = C_AuctionHouse.GetItemSearchResultInfo(key, i)
			if r then
				-- [game] A gear or recipe row is one price with the pieces listed at it: quantity is how many pieces,
				-- owners who listed them, and buyoutAmount is the price of ONE piece (what Blizzard's list shows).
				-- Item Sniper learned the same (ItemSniper.lua, 1.74.0).
				local qty = (r.quantity and r.quantity > 0) and r.quantity or 1
				local price = r.buyoutAmount
				if not price or price == 0 then price = r.bidAmount or r.minBid end
				AddRows(list, r.owners, qty, price, TimeLeftText(r.timeLeft) or SecondsText(r.timeLeftSeconds),
					r.auctionID, r.containsOwnerItem, true, r.totalNumberOfOwners)
			end
		end
	end
	return list
end

local function HasFull(scan)
	if scan.isCommodity then
		return C_AuctionHouse.HasFullCommoditySearchResults(scan.itemKey.itemID)
	end
	return C_AuctionHouse.HasFullItemSearchResults(scan.itemKey)
end

local function RequestMore(scan)
	if scan.isCommodity then
		return C_AuctionHouse.RequestMoreCommoditySearchResults(scan.itemKey.itemID)
	end
	return C_AuctionHouse.RequestMoreItemSearchResults(scan.itemKey)
end

-- The scan in progress, or nil.
local scan

local function Finish()
	local s = scan
	scan = nil
	if s.ticker then s.ticker:Cancel() end
	local list = ReadRows(s)
	list.complete = s.full or nil
	local nRows = #list.rows
	local nSellers = #CC.Sellers(list)
	CC.SaveList(list)
	CC.lastList = list
	local nGone = 0
	for _, e in ipairs(CC.Sellers(list)) do if e.gone then nGone = nGone + 1 end end
	local msg = string.format("%s: %d listing%s from %d seller%s saved.", list.itemName, nRows,
		nRows == 1 and "" or "s", nSellers, nSellers == 1 and "" or "s")
	if nGone > 0 then
		msg = msg .. string.format(" %d seller%s from earlier scans no longer listed (kept, marked gone).", nGone,
			nGone == 1 and "" or "s")
	end
	if list.unknownRows > 0 then
		msg = msg .. string.format(" %d listing%s came without a seller name.", list.unknownRows,
			list.unknownRows == 1 and "" or "s")
	end
	if not s.full then msg = msg .. " (Not every page arrived.)" end
	CC.Print(msg .. " Open a mailbox to send offers.")
	if nSellers == 0 and list.unknownRows > 0 then
		CC.Print("The server gave no seller names on this page. Try /coldcall deep (a whole-house scan).")
	end
	if CC.UpdateScanButtons then CC.UpdateScanButtons() end
end

local function Tick()
	local s = scan
	if not s then return end
	local now = GetTime()
	if HasFull(s) then s.full = true; Finish(); return end
	if now - s.startedAt > SCAN_TIMEOUT or s.pages >= MAX_PAGES then Finish(); return end
	if s.waitingSince and now - s.waitingSince < PAGE_WAIT then return end
	if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
	s.pages = s.pages + 1
	s.waitingSince = now
	if RequestMore(s) then s.full = true; Finish() end
end

-- (0.4.1) only this item's own result events end the wait for a page: another addon's search (Item Sniper's scan sends
-- one every 0.65 s) used to end it, and the next tick asked for the same page again while it was still on its way
local function OnPageAdded(arg)
	local s = scan
	if not s then return end
	if type(arg) == "table" then -- ITEM_SEARCH_RESULTS_*: the item key
		if arg.itemID ~= s.itemKey.itemID then return end
	elseif type(arg) == "number" then -- COMMODITY_SEARCH_RESULTS_ADDED: the item ID
		if arg ~= s.itemKey.itemID then return end
	elseif not s.isCommodity then return end -- COMMODITY_SEARCH_RESULTS_RECEIVED names no item: a gear scan ignores it
	s.waitingSince = nil
end
CC.On("ITEM_SEARCH_RESULTS_ADDED", OnPageAdded)
CC.On("ITEM_SEARCH_RESULTS_UPDATED", OnPageAdded)
CC.On("COMMODITY_SEARCH_RESULTS_ADDED", OnPageAdded)
CC.On("COMMODITY_SEARCH_RESULTS_RECEIVED", OnPageAdded)
CC.On("AUCTION_HOUSE_CLOSED", function()
	if scan then Finish() end
	if deep then CC.StopDeep() end -- (0.4.1) no answer comes once it is closed; a read of 0 items must not be saved
end)

-- What the item page shows now: itemKey, isCommodity; or nil.
function CC.CurrentItemPage()
	local ah = AuctionHouseFrame
	if not ah or not ah:IsShown() then return nil end
	if ah.ItemBuyFrame and ah.ItemBuyFrame:IsShown() and ah.ItemBuyFrame.itemKey then
		return ah.ItemBuyFrame.itemKey, false
	end
	local cf = ah.CommoditiesBuyFrame
	if cf and cf:IsShown() and cf.GetItemID then
		local id = cf:GetItemID()
		if id then
			-- Forever files commodities under a key carrying the item level (quick start, section 5); the rows are
			-- read by item ID, so the plain key is only the list's name here.
			return C_AuctionHouse.MakeItemKey(id), true
		end
	end
	return nil
end

function CC.StartScan()
	if scan then CC.Print("a list is already being made.") return end
	local itemKey, isCommodity = CC.CurrentItemPage()
	if not itemKey then
		CC.Print("open an item's page at the auction house first (search, then click the item).")
		return
	end
	scan = { itemKey = itemKey, isCommodity = isCommodity, startedAt = GetTime(), pages = 0 }
	if HasFull(scan) then scan.full = true; Finish(); return end
	scan.ticker = C_Timer.NewTicker(0.25, Tick)
	if CC.UpdateScanButtons then CC.UpdateScanButtons() end
end

function CC.IsScanning() return scan ~= nil end

-- Drops whatever is in progress without saving: the list being read and the deep scan (Pause calls this).
function CC.Stop()
	if scan then
		if scan.ticker then scan.ticker:Cancel() end
		scan = nil
		if CC.UpdateScanButtons then CC.UpdateScanButtons() end
	end
	if CC.StopDeep then CC.StopDeep() end
end

-- The button ------------------------------------------------------------------------------------------------------

CC.scanButtons = {}

local function MakeButton(parent)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(130, 22)
	b:SetText("Cold call list")
	if parent.BackButton then
		b:SetPoint("LEFT", parent.BackButton, "RIGHT", 8, 0)
	else
		b:SetPoint("TOPLEFT", parent, "TOPLEFT", 140, -2)
	end
	b:SetScript("OnClick", function() if CC.paused then return end CC.StartScan() end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Cold call list", 1, 1, 1, 1, true)
		GameTooltip:AddLine("Saves every listing on this page with its seller, price, quantity and time left. "
			.. "Open a mailbox to send each seller an offer.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	CC.scanButtons[#CC.scanButtons + 1] = b
	return b
end

function CC.UpdateScanButtons()
	for _, b in ipairs(CC.scanButtons) do
		b:SetText(scan and "Reading..." or "Cold call list")
		if scan then b:Disable() else b:Enable() end
	end
end

local attached = false
local function Attach()
	if attached or not AuctionHouseFrame then return end
	attached = true
	if AuctionHouseFrame.ItemBuyFrame then MakeButton(AuctionHouseFrame.ItemBuyFrame) end
	if AuctionHouseFrame.CommoditiesBuyFrame then MakeButton(AuctionHouseFrame.CommoditiesBuyFrame) end
end
CC.AttachScanButtons = Attach

CC.On("ADDON_LOADED", function(name)
	if name == "Blizzard_AuctionHouseUI" then Attach() end
end)
CC.On("AUCTION_HOUSE_SHOW", Attach)
CC.On("PLAYER_LOGIN", Attach)

-- Deep scan: the whole house, filtered to one item ------------------------------------------------------------------
-- ReplicateItems hands the client every auction of the house, each with its owner. It is the fallback for when the
-- item page's rows come without seller names. Its cost and cooldown on Forever are not measured [unverified]; the
-- reading is spread over frames so a big house does not stall the game.

local deep
local DEEP_PER_FRAME = 500
local DEEP_SETTLE = 2 -- seconds after the first REPLICATE_ITEM_LIST_UPDATE before reading (names arrive late)

local function DeepRead()
	local d = deep
	if not d then return end -- (0.4.1) Pause or Stop during the 2 s settle: nothing to read (it indexed nil before)
	local total = C_AuctionHouse.GetNumReplicateItems() or 0
	if total == 0 then -- (0.4.1) nothing came (the house closed during the settle, say): saving this would mark every seller gone
		deep = nil
		CC.Print("deep scan: the game handed over no auctions. Nothing saved; try again.")
		return
	end
	local list = NewList(d.itemKey, d.isCommodity)
	list.source = "deep"
	local i = 0
	local runner
	runner = CreateFrame("Frame")
	d.runner = runner
	runner:SetScript("OnUpdate", function()
		if CC.paused or deep ~= d then runner:SetScript("OnUpdate", nil) return end -- stopped (Pause / CC.Stop)
		local stop = math.min(total, i + DEEP_PER_FRAME)
		for idx = i + 1, stop do
			local info = { C_AuctionHouse.GetReplicateItemInfo(idx) }
			local count, minBid, buyout, owner, ownerFull, itemID = info[3], info[8], info[10], info[14], info[15], info[17]
			if itemID == d.itemKey.itemID then
				local qty = (count and count > 0) and count or 1
				local price = (buyout and buyout > 0) and buyout or minBid
				local band = C_AuctionHouse.GetReplicateItemTimeLeft and C_AuctionHouse.GetReplicateItemTimeLeft(idx)
				local who = ownerFull or owner
				AddRows(list, who and { who } or {}, qty, price and math.floor(price / qty) or nil,
					TimeLeftText(band), nil, false)
			end
		end
		i = stop
		if i >= total then
			runner:SetScript("OnUpdate", nil)
			deep = nil
			list.complete = true
			local nRows, nSellers = #list.rows, #CC.Sellers(list)
			CC.SaveList(list)
			CC.lastList = list
			CC.Print(string.format("deep scan of %d auctions: %s has %d listing%s from %d seller%s.", total,
				list.itemName, nRows, nRows == 1 and "" or "s", nSellers, nSellers == 1 and "" or "s"))
		end
	end)
end

CC.On("REPLICATE_ITEM_LIST_UPDATE", function()
	if deep and not deep.settling then
		deep.settling = true
		C_Timer.After(DEEP_SETTLE, DeepRead)
	end
end)

function CC.StopDeep()
	if deep and deep.runner then deep.runner:SetScript("OnUpdate", nil) end
	deep = nil
end

function CC.DeepScan()
	if deep then CC.Print("a deep scan is already running.") return end
	if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
		CC.Print("open the auction house first.")
		return
	end
	local itemKey, isCommodity = CC.CurrentItemPage()
	if not itemKey and CC.lastList then
		itemKey = C_AuctionHouse.MakeItemKey(CC.lastList.itemID, CC.lastList.itemLevel, CC.lastList.itemSuffix)
		isCommodity = CC.lastList.isCommodity
	end
	if not itemKey then CC.Print("open an item's page first, so the scan knows which item to keep.") return end
	if not C_AuctionHouse.ReplicateItems then CC.Print("this client has no whole-house scan.") return end
	local d = { itemKey = itemKey, isCommodity = isCommodity }
	deep = d
	CC.Print("deep scan started; this can take a while on a big house.")
	C_AuctionHouse.ReplicateItems()
	C_Timer.After(60, function()
		if deep == d and not d.settling then
			deep = nil
			CC.Print("the deep scan got no answer within a minute (it may be on cooldown). Try again later.")
		end
	end)
end
