-- A small fake WoW client for AH Cold Call's tests. It has only what this addon calls, as close to Forever's
-- client (interface 16001) as the forever branch of Gethe/wow-ui-source shows. When the game disagrees, the game
-- wins: fix this file to match.
local W = { now = 1000, clock = 1700000000, events = {}, frames = {}, timers = {}, printed = {}, mailSent = {} }
WOWSTUB = W

-- Frames ---------------------------------------------------------------------------------------------------------
local Frame = {}
local function noop() end
Frame.__index = function(self, k)
	local m = rawget(Frame, k)
	if m then return m end
	return noop -- every widget method the tests don't care about
end

function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:RegisterEvent(e)
	W.events[e] = W.events[e] or {}
	table.insert(W.events[e], self)
end
function Frame:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Frame:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function Frame:IsShown() return self.shown end
function Frame:SetText(t) self.text = t end
function Frame:GetText() return self.text or "" end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:IsEnabled() return self.enabled end
function Frame:SetChecked(v) self.checked = v and true or false end
function Frame:GetChecked() return self.checked end
function Frame:HasFocus() return false end
function Frame:CreateFontString() return W.NewFrame("FontString", nil, self) end
function Frame:CreateTexture() return W.NewFrame("Texture", nil, self) end
function Frame:HookScript(name, fn)
	local old = self.scripts[name]
	self.scripts[name] = old and function(...) old(...); fn(...) end or fn
end
-- Geometry, as the game keeps it: anchors (GetPoint answers with the parent named; a second SetPoint for the same
-- point replaces the first), sizes, and a parent that can change.
function Frame:GetObjectType() return self.kind end
function Frame:GetParent() return self.parent end
function Frame:SetParent(p) self.parent = p end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetWidth(w) self.w = w end
function Frame:GetWidth() return rawget(self, "w") or 0 end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(point, rel, relPoint, x, y)
	if rel == nil or type(rel) == "number" then rel, relPoint, x, y = self.parent, point, rel, relPoint
	elseif type(relPoint) == "number" then relPoint, x, y = point, relPoint, x end
	local n, pts = { point, rel, relPoint or point, x or 0, y or 0 }, rawget(self, "points") or {}
	self.points = pts
	for i, q in ipairs(pts) do if q[1] == point then pts[i] = n return end end
	pts[#pts + 1] = n
end
function Frame:SetAllPoints(rel) rel = rel or self.parent; self.points = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } } end
function Frame:GetNumPoints() return #(rawget(self, "points") or {}) end
function Frame:GetPoint(i) local q = (rawget(self, "points") or {})[i or 1]; if q then return unpack(q, 1, 5) end end
function Frame:Click(button)
	if self.enabled == false then return end
	if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end
end

function W.NewFrame(kind, name, parent)
	local f = setmetatable({ kind = kind, scripts = {}, shown = kind ~= "Frame" or true, enabled = true,
		parent = parent }, Frame)
	if name then _G[name] = f end
	W.frames[#W.frames + 1] = f
	return f
end

function CreateFrame(kind, name, parent) return W.NewFrame(kind, name, parent) end
UIParent = W.NewFrame("Frame", "UIParent")
GameTooltip = W.NewFrame("GameTooltip", "GameTooltip")
UISpecialFrames = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(W.printed, msg) end }
BackdropTemplateMixin = {}

-- Events and time ------------------------------------------------------------------------------------------------
function W.fire(event, ...)
	for _, f in ipairs(W.events[event] or {}) do
		if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end

function GetTime() return W.now end
function time() return W.clock + math.floor(W.now) end

C_Timer = {}
function C_Timer.After(sec, fn) table.insert(W.timers, { at = W.now + sec, fn = fn }) end
function C_Timer.NewTicker(sec, fn)
	local t = { every = sec, fn = fn, at = W.now + sec }
	function t:Cancel() self.cancelled = true end
	table.insert(W.timers, t)
	return t
end

-- Runs game time forward in 0.05 s steps: timers, then OnUpdate scripts.
function W.run(seconds)
	local stop = W.now + seconds
	while W.now < stop do
		W.now = W.now + 0.05
		local due = {}
		for i = #W.timers, 1, -1 do
			local t = W.timers[i]
			if t.cancelled then
				table.remove(W.timers, i)
			elseif t.at <= W.now then
				due[#due + 1] = t
				if t.every then t.at = W.now + t.every else table.remove(W.timers, i) end
			end
		end
		for _, t in ipairs(due) do if not t.cancelled then t.fn(t) end end
		for _, f in ipairs(W.frames) do
			if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.05) end
		end
	end
end

-- Misc API ---------------------------------------------------------------------------------------------------------
function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function hooksecurefunc(a, b, c)
	local tbl, name, fn = _G, a, b
	if type(a) == "table" then tbl, name, fn = a, b, c end
	local orig = tbl[name]
	tbl[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
SlashCmdList = {}
function GetRealmName() return "Testrealm" end
C_AddOns = { GetAddOnMetadata = function(_, key) return key == "Version" and "test" or nil end }
TIME_LEFT_SHORT, TIME_LEFT_MEDIUM, TIME_LEFT_LONG, TIME_LEFT_VERY_LONG = "Short", "Medium", "Long", "Very Long"
Enum = { AuctionHouseTimeLeftBand = { Short = 0, Medium = 1, Long = 2, VeryLong = 3 } }

W.items = {}  -- [itemID] = { name = ..., link = ... }
C_Item = {}
function C_Item.GetItemInfo(id)
	local it = W.items[id]
	if not it then return nil end
	return it.name, it.link or ("[" .. it.name .. "]")
end

-- Auction house ------------------------------------------------------------------------------------------------------
-- W.ah.items[itemID] = { rows = { ItemSearchResultInfo... }, pageSize = n (rows handed out per page) }
-- W.ah.commodities[itemID] = same, rows are CommoditySearchResultInfo.
W.ah = { items = {}, commodities = {}, given = {}, requests = 0, ready = true, replicate = {} }
C_AuctionHouse = {}
local AH = C_AuctionHouse
function AH.MakeItemKey(itemID, itemLevel, itemSuffix)
	return { itemID = itemID, itemLevel = itemLevel or 0, itemSuffix = itemSuffix or 0, battlePetSpeciesID = 0 }
end
function AH.GetItemKeyInfo(key)
	local it = W.items[key.itemID]
	return it and { itemID = key.itemID, itemName = it.name } or nil
end
function AH.IsThrottledMessageSystemReady() return W.ah.ready end

local function Given(kind, id, src)
	local k = kind .. id
	if not W.ah.given[k] then
		W.ah.given[k] = math.min(#src.rows, src.pageSize or #src.rows)
	end
	return W.ah.given[k]
end
local function More(kind, id, src, event)
	W.ah.requests = W.ah.requests + 1
	local k = kind .. id
	local before = Given(kind, id, src)
	W.ah.given[k] = math.min(#src.rows, before + (src.pageSize or #src.rows))
	C_Timer.After(0.3, function() W.fire(event) end)
	return W.ah.given[k] >= #src.rows
end

function AH.GetNumItemSearchResults(key)
	local src = W.ah.items[key.itemID]; return src and Given("i", key.itemID, src) or 0
end
function AH.GetItemSearchResultInfo(key, i) local src = W.ah.items[key.itemID]; return src and src.rows[i] end
function AH.HasFullItemSearchResults(key)
	local src = W.ah.items[key.itemID]; return not src or Given("i", key.itemID, src) >= #src.rows
end
function AH.RequestMoreItemSearchResults(key)
	local src = W.ah.items[key.itemID]; return More("i", key.itemID, src, "ITEM_SEARCH_RESULTS_ADDED")
end
function AH.GetNumCommoditySearchResults(id)
	local src = W.ah.commodities[id]; return src and Given("c", id, src) or 0
end
function AH.GetCommoditySearchResultInfo(id, i) local src = W.ah.commodities[id]; return src and src.rows[i] end
function AH.HasFullCommoditySearchResults(id)
	local src = W.ah.commodities[id]; return not src or Given("c", id, src) >= #src.rows
end
function AH.RequestMoreCommoditySearchResults(id)
	local src = W.ah.commodities[id]; return More("c", id, src, "COMMODITY_SEARCH_RESULTS_ADDED")
end

-- W.ah.replicate = { { count=, buyout=, minBid=, owner=, itemID=, band= }, ... }
function AH.ReplicateItems()
	W.ah.replicateCalls = (W.ah.replicateCalls or 0) + 1
	C_Timer.After(1, function() W.fire("REPLICATE_ITEM_LIST_UPDATE") end)
end
function AH.GetNumReplicateItems() return #W.ah.replicate end
function AH.GetReplicateItemInfo(i)
	local r = W.ah.replicate[i]
	return "name", 1, r.count, 1, true, 1, nil, r.minBid or 0, 0, r.buyout or 0, 0, nil, nil, r.owner, r.owner, 0,
		r.itemID, true
end
function AH.GetReplicateItemTimeLeft(i) return W.ah.replicate[i].band end

-- The Blizzard auction house UI, loaded on demand: just the frames the addon touches.
function W.loadAuctionUI()
	AuctionHouseFrame = W.NewFrame("Frame", "AuctionHouseFrame")
	AuctionHouseFrame.shown = false
	local ib = W.NewFrame("Frame", nil, AuctionHouseFrame)
	ib.BackButton = W.NewFrame("Button", nil, ib)
	ib.shown = false
	local cb = W.NewFrame("Frame", nil, AuctionHouseFrame)
	cb.BackButton = W.NewFrame("Button", nil, cb)
	cb.shown = false
	function cb:GetItemID() return self.itemID end
	AuctionHouseFrame.ItemBuyFrame = ib
	AuctionHouseFrame.CommoditiesBuyFrame = cb
	W.fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
end

-- Opens an item's page as Blizzard's list does after a click in the search results.
function W.openItemPage(itemID, isCommodity)
	AuctionHouseFrame.shown = true
	local ib, cb = AuctionHouseFrame.ItemBuyFrame, AuctionHouseFrame.CommoditiesBuyFrame
	ib.shown, cb.shown = false, false
	if isCommodity then
		cb.itemID = itemID; cb.shown = true
	else
		ib.itemKey = AH.MakeItemKey(itemID); ib.shown = true
	end
end

-- Finds the addon's button on a frame (the child whose text matches).
function W.findButton(parent, text)
	for _, f in ipairs(W.frames) do
		if f.parent == parent and f.kind == "Button" and f.text == text then return f end
	end
end

-- Mailbox ------------------------------------------------------------------------------------------------------------
MailFrame = W.NewFrame("Frame", "MailFrame")
MailFrame.shown = false
SendMailNameEditBox = W.NewFrame("EditBox", "SendMailNameEditBox")
SendMailSubjectEditBox = W.NewFrame("EditBox", "SendMailSubjectEditBox")
SendMailBodyEditBox = W.NewFrame("EditBox", "SendMailBodyEditBox")
W.mailTab = 1
function MailFrameTab_OnClick(_, tab) W.mailTab = tab end
function SendMailFrame_Update() end
function SendMail(name, subject, body)
	table.insert(W.mailSent, { name = name, subject = subject, body = body })
	C_Timer.After(0.5, function()
		if W.mailFails then W.fire("MAIL_FAILED") else W.fire("MAIL_SEND_SUCCESS") end
	end)
end
-- W.inbox = { { sender=, subject=, cod=, daysLeft=, itemCount= }, ... }
W.inbox = {}
function GetInboxNumItems() return #W.inbox end
function GetInboxHeaderInfo(i)
	local m = W.inbox[i]
	return nil, nil, m.sender, m.subject, 0, m.cod or 0, m.daysLeft, m.itemCount or 0, false, false, false, true
end
function W.openMailbox() MailFrame.shown = true; W.fire("MAIL_SHOW") end
function W.closeMailbox() MailFrame.shown = false; W.fire("MAIL_CLOSED") end


-- (0.4.0) The game's options panel (Blizzard_Settings_Shared on the forever branch): a canvas category is the
-- addon's own frame; the panel calls frame:OnRefresh() when it shows. W.settings.opened lists what
-- Settings.OpenToCategory was asked to open.
W.settings = { categories = {}, addOn = {}, opened = {} }
Settings = { VarType = { Boolean = "boolean" }, Default = { True = true, False = false } }
function Settings.RegisterCanvasLayoutCategory(frame, name)
	local c = { name = name, frame = frame, ID = 1000 + #W.settings.categories }
	function c:GetID() return self.ID end
	function c:GetName() return self.name end
	W.settings.categories[#W.settings.categories + 1] = c
	return c
end
function Settings.RegisterAddOnCategory(c) W.settings.addOn[#W.settings.addOn + 1] = c end
function Settings.OpenToCategory(id) W.settings.opened[#W.settings.opened + 1] = id end

-- The slash command, as typed
function W.slash(text) SlashCmdList.AHCOLDCALL(text) end
-- The newest chat line holding the pattern, or nil
function W.lastChat(pattern)
	for i = #W.printed, 1, -1 do if W.printed[i]:find(pattern) then return W.printed[i] end end
	return nil
end

return W
