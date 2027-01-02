-- AH Cold Call: core. Saved data, money text, the offer price, the message, the slash command.
local ADDON_NAME, ns = ...
local CC = {}
_G.AHColdCall = CC

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
CC.version = (GetMeta and GetMeta(ADDON_NAME, "Version")) or "?"

CC.MAX_LISTS = 30

CC.DEFAULT_TEMPLATE = "Hi, if your {item} doesn't sell on the AH I'd be up for buying it from you COD for {price}."
CC.DEFAULT_SUBJECT = "Your {item} on the AH"
CC.DEFAULT_GONE_TEMPLATE = "Hi, if you don't want to re-list your {item}, I'd be up for buying it from you COD for {price}."

local DEFAULTS = {
	lists = {},            -- [listKey] = list (see Scan.lua for its fields)
	order = {},            -- listKeys, newest first
	contacted = {},        -- ["seller|itemID"] = time() the mail went out
	outreach = {},         -- offers sent, oldest first (see Tracker.lua)
	priceMode = "percent", -- "percent" (off the seller's cheapest listing) or "fixed"
	percentOff = 15,
	fixedPrice = 0,        -- copper per unit
	template = CC.DEFAULT_TEMPLATE,
	goneTemplate = CC.DEFAULT_GONE_TEMPLATE, -- for sellers whose listing has fallen off
	subject = CC.DEFAULT_SUBJECT,
	skipContacted = false, -- hide sellers already mailed about this item
	paused = false,        -- the off switch (Pause.lua)
}

local db
function CC.DB() return db end

function CC.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffAH Cold Call:|r " .. tostring(msg))
end

-- Money ---------------------------------------------------------------------------------------------------------

-- Plain coin text for a mail body (mail cannot show coin icons): "21g 39s 99c", zero parts left out.
function CC.MoneyText(copper)
	copper = math.floor(tonumber(copper) or 0)
	if copper <= 0 then return "0c" end
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. "g" end
	if s > 0 then parts[#parts + 1] = s .. "s" end
	if c > 0 then parts[#parts + 1] = c .. "c" end
	return table.concat(parts, " ")
end

-- Reads "20", "20.5" (gold), "20g 50s", "20g50s3c", "75s". Returns copper, or nil when it cannot be read.
function CC.ParseMoney(text)
	if type(text) ~= "string" then return nil end
	local t = text:lower():gsub("%s+", "")
	if t == "" then return nil end
	local plain = tonumber(t)
	if plain then
		if plain < 0 then return nil end
		return math.floor(plain * 10000 + 0.5)
	end
	local total, rest = 0, t
	local found = false
	for _, unit in ipairs({ { "g", 10000 }, { "s", 100 }, { "c", 1 } }) do
		local num, after = rest:match("^(%d+%.?%d*)" .. unit[1] .. "(.*)$")
		if num then
			total = total + tonumber(num) * unit[2]
			rest = after
			found = true
		end
	end
	if not found or rest ~= "" then return nil end
	return math.floor(total + 0.5)
end

-- The offer, per unit, for a seller whose cheapest listing is listedUnit copper each.
-- Above 1 gold it is rounded down to whole silver so the mail reads cleanly.
function CC.OfferFor(listedUnit)
	local offer
	if db.priceMode == "fixed" then
		offer = db.fixedPrice or 0
	else
		local pct = tonumber(db.percentOff) or 0
		if pct < 0 then pct = 0 elseif pct > 100 then pct = 100 end
		offer = math.floor((listedUnit or 0) * (100 - pct) / 100)
	end
	if offer >= 10000 then offer = math.floor(offer / 100) * 100 end
	return offer
end

-- Lists ---------------------------------------------------------------------------------------------------------

function CC.ListKey(itemKey)
	return string.format("%d:%d:%d", itemKey.itemID or 0, itemKey.itemLevel or 0, itemKey.itemSuffix or 0)
end

local function ShortName(name) return name and (name:match("^[^-]+") or name):lower() or "" end

-- A new list of an item keeps the sellers of the old one whose listings have fallen off, marked gone, so they can
-- still get an offer. Only a complete list (every page, every row named) can say a seller is gone; an incomplete
-- one carries the old rows over as they were.
local function CarryOver(old, list)
	if not old or old == list then return end
	local present = {}
	for _, row in ipairs(list.rows) do
		if row.seller then present[ShortName(row.seller)] = true end
	end
	local certain = list.complete and (list.unknownRows or 0) == 0
	for _, row in ipairs(old.rows or {}) do
		if row.seller and not present[ShortName(row.seller)] then
			local kept = {}
			for k, v in pairs(row) do kept[k] = v end
			if certain or row.gone then
				kept.gone = true
				kept.goneAt = row.goneAt or list.scannedAt
			end
			list.rows[#list.rows + 1] = kept
		end
	end
end
CC.CarryOver = CarryOver

function CC.SaveList(list)
	local key = list.key
	CarryOver(db.lists[key], list)
	db.lists[key] = list
	for i = #db.order, 1, -1 do
		if db.order[i] == key then table.remove(db.order, i) end
	end
	table.insert(db.order, 1, key)
	while #db.order > CC.MAX_LISTS do
		local old = table.remove(db.order)
		db.lists[old] = nil
	end
	if CC.CheckListAgainstOutreach then CC.CheckListAgainstOutreach(list) end
	if CC.OnListsChanged then CC.OnListsChanged(key) end
end

function CC.RemoveList(key)
	db.lists[key] = nil
	for i = #db.order, 1, -1 do
		if db.order[i] == key then table.remove(db.order, i) end
	end
	if CC.OnListsChanged then CC.OnListsChanged() end
end

local function ContactKey(seller, itemID) return string.lower(seller) .. "|" .. tostring(itemID) end
function CC.WasContacted(seller, itemID) return db.contacted[ContactKey(seller, itemID)] end
function CC.MarkContacted(seller, itemID) db.contacted[ContactKey(seller, itemID)] = time() end
function CC.ClearContacted(seller, itemID) db.contacted[ContactKey(seller, itemID)] = nil end

-- One entry per seller: their cheapest unit price, units listed, number of listings, time left on the cheapest.
-- Rows whose seller the server did not name are left out (list.unknownRows counts them).
function CC.Sellers(list)
	local bySeller, out = {}, {}
	for _, row in ipairs(list.rows or {}) do
		if row.seller then
			local e = bySeller[row.seller]
			if not e then
				e = { seller = row.seller, quantity = 0, listings = 0, shared = false, gone = true }
				bySeller[row.seller] = e
				out[#out + 1] = e
			end
			if not row.gone then e.gone = false end
			if row.goneAt and (not e.goneAt or row.goneAt > e.goneAt) then e.goneAt = row.goneAt end
			e.listings = e.listings + 1
			e.quantity = e.quantity + (row.quantity or 0)
			if row.shared then e.shared = true end
			if row.unitPrice and (not e.unitPrice or row.unitPrice < e.unitPrice) then
				e.unitPrice = row.unitPrice
				e.timeLeft = row.timeLeft
			end
		end
	end
	for _, e in ipairs(out) do
		if not e.gone then e.goneAt = nil end
	end
	table.sort(out, function(a, b)
		if a.gone ~= b.gone then return not a.gone end -- still listed first
		if (a.unitPrice or 0) ~= (b.unitPrice or 0) then return (a.unitPrice or 0) < (b.unitPrice or 0) end
		return a.seller < b.seller
	end)
	return out
end

-- Message -------------------------------------------------------------------------------------------------------

local function Fill(template, fields)
	return (template:gsub("{(%w+)}", function(k)
		local v = fields[k]
		if v == nil then return "{" .. k .. "}" end
		return tostring(v)
	end))
end

-- Returns subject, body for one seller entry of a list.
function CC.BuildMail(list, entry)
	local offer = CC.OfferFor(entry.unitPrice)
	local price = CC.MoneyText(offer)
	if (entry.quantity or 0) > 1 then price = price .. " each" end
	local fields = {
		item = list.itemName or ("item " .. tostring(list.itemID)),
		price = price,
		qty = entry.quantity or 1,
		seller = (entry.seller or ""):match("^[^-]+") or entry.seller,
		listed = CC.MoneyText(entry.unitPrice),
	}
	local subject = Fill(db.subject ~= "" and db.subject or CC.DEFAULT_SUBJECT, fields)
	local template = db.template ~= "" and db.template or CC.DEFAULT_TEMPLATE
	if entry.gone then
		template = (db.goneTemplate and db.goneTemplate ~= "") and db.goneTemplate or CC.DEFAULT_GONE_TEMPLATE
	end
	local body = Fill(template, fields)
	return subject:sub(1, 64), body, offer
end

-- Events --------------------------------------------------------------------------------------------------------

CC.handlers = {}
local ev = CreateFrame("Frame")
CC.eventFrame = ev
ev:SetScript("OnEvent", function(_, event, ...)
	if CC.paused and not CC.PAUSE_OK[event] then return end -- the off switch (Pause.lua)
	local list = CC.handlers[event]
	if list then for _, fn in ipairs(list) do fn(...) end end
end)

function CC.On(event, fn)
	if not CC.handlers[event] then
		CC.handlers[event] = {}
		ev:RegisterEvent(event)
	end
	table.insert(CC.handlers[event], fn)
end

CC.On("ADDON_LOADED", function(name)
	if name ~= ADDON_NAME then return end
	AHColdCallDB = AHColdCallDB or {}
	db = AHColdCallDB
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = type(v) == "table" and {} or v end
	end
	db.settingsVersion = db.settingsVersion or 1
	db.columns = db.columns or {}
	function ns.Columns.store() return db.columns end
	ns.Columns.Load()
end)

-- Slash command ---------------------------------------------------------------------------------------------------

SLASH_AHCOLDCALL1 = "/coldcall"
SLASH_AHCOLDCALL2 = "/ahcc"
SlashCmdList.AHCOLDCALL = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	local word, rest = msg:match("^(%S+)%s*(.*)$")
	word = word or ""
	if word == "pause" then
		CC.PauseCommand(rest)
	elseif word == "settings" or word == "options" or (CC.paused and msg == "") then
		CC.ToggleSettings()
	elseif word == "version" then
		CC.Print("version " .. CC.version)
	elseif word == "columns" then
		Columns.Slash(rest, CC.Print)
	elseif word == "help" or (not CC.paused and msg ~= "" and msg ~= "show" and msg ~= "hide" and msg ~= "deep" and msg ~= "reset contacted") then
		CC.Print("/coldcall show | hide | deep | reset contacted | settings | columns [reset] | pause [on|off] | version")
		CC.Print("Make a list with the Cold call list button on an auction house item page, then open a mailbox.")
	elseif CC.paused then
		CC.Print("paused. /coldcall pause off (or untick Pause in the settings) resumes it.")
	elseif msg == "" or msg == "show" then
		if CC.ToggleMailPanel then CC.ToggleMailPanel(true) end
	elseif msg == "hide" then
		if CC.ToggleMailPanel then CC.ToggleMailPanel(false) end
	elseif msg == "deep" then
		if CC.DeepScan then CC.DeepScan() end
	elseif msg == "reset contacted" then
		wipe(db.contacted)
		CC.Print("forgot who was mailed.")
		if CC.RefreshMailPanel then CC.RefreshMailPanel() end
	end
end
