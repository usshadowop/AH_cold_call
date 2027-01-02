-- AH Cold Call: the panel beside the mailbox. Pick a saved list, set the offer (a percentage off each seller's
-- cheapest listing, or a fixed price per unit), and press Mail on a seller to fill in the Send Mail tab. The mail
-- is not sent by the addon: you read it and press Send yourself.
local CC = AHColdCall

local ROWS = 14
local ROW_H = 20
local WIDTH = 460
local SENT_ITEM_W = 122 -- the item name under Sent: up to the offer
local Columns = select(2, ...).Columns

local panel
local current = 1     -- index into db.order
local offset = 0      -- first seller shown
local mode = "sellers" -- "sellers" (the chosen list) or "sent" (offers sent so far)
local pending         -- { seller, itemID } of the mail filled in last
local sending         -- the same, once SendMail was called for it

local function DB() return CC.DB() end

local function CurrentList()
	local db = DB()
	if #db.order == 0 then return nil end
	if current > #db.order then current = #db.order end
	if current < 1 then current = 1 end
	return db.lists[db.order[current]], db.order[current]
end

local function AtMailbox() return MailFrame and MailFrame:IsShown() end

local function VisibleSellers(list)
	local all = CC.Sellers(list)
	if not DB().skipContacted then return all end
	local out = {}
	for _, e in ipairs(all) do
		if not CC.WasContacted(e.seller, list.itemID) then out[#out + 1] = e end
	end
	return out
end

local function AgoText(t)
	local d = time() - (t or 0)
	if d < 3600 then return string.format("%dm ago", math.max(1, math.floor(d / 60))) end
	if d < 86400 then return string.format("%dh ago", math.floor(d / 3600)) end
	return string.format("%dd ago", math.floor(d / 86400))
end

-- Filling in the Send Mail tab --------------------------------------------------------------------------------------

function CC.ComposeMail(list, entry)
	if not AtMailbox() then
		CC.Print("open a mailbox first.")
		return false
	end
	local subject, body, offer = CC.BuildMail(list, entry)
	if MailFrameTab_OnClick then MailFrameTab_OnClick(nil, 2) end
	local nameBox = SendMailNameEditBox
	local subjectBox = SendMailSubjectEditBox
	local bodyBox = SendMailBodyEditBox or MailEditBox
	if not (nameBox and subjectBox and bodyBox) then
		CC.Print("could not find the Send Mail boxes.")
		return false
	end
	nameBox:SetText(entry.seller)
	subjectBox:SetText(subject)
	bodyBox:SetText(body)
	if bodyBox.SetCursorPosition then bodyBox:SetCursorPosition(0) end
	if SendMailFrame_Update then SendMailFrame_Update() end
	pending = {
		seller = entry.seller, itemID = list.itemID, itemName = list.itemName, offer = offer,
		listed = entry.unitPrice, quantity = entry.quantity, timeLeft = entry.timeLeft, subject = subject,
	}
	return true
end

local function SameName(a, b)
	if not a or not b then return false end
	a, b = a:lower(), b:lower()
	if a == b then return true end
	return a:match("^[^-]+") == b:match("^[^-]+")
end

-- A seller counts as mailed only once the game says the mail went out.
if hooksecurefunc and SendMail then
	hooksecurefunc("SendMail", function(recipient)
		if CC.paused then return end
		if pending and SameName(recipient, pending.seller) then sending = pending else sending = nil end
	end)
end
CC.On("MAIL_SEND_SUCCESS", function()
	if sending then
		CC.RecordSent(sending)
		sending, pending = nil, nil
		if CC.RefreshMailPanel then CC.RefreshMailPanel() end
	end
end)
CC.On("MAIL_FAILED", function() sending = nil end)

-- The panel -----------------------------------------------------------------------------------------------------

local function Label(parent, text, template)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormalSmall")
	fs:SetText(text)
	return fs
end

local function EditBox(parent, width)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(width, 20)
	e:SetAutoFocus(false)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	return e
end

local function Tooltip(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title, 1, 1, 1, 1, true)
		if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local Refresh, RefreshSent

local function Build()
	local db = DB()
	panel = CreateFrame("Frame", "AHColdCallPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetSize(WIDTH, 144 + ROWS * ROW_H + 40)
	panel:SetFrameStrata("HIGH")
	if panel.SetBackdrop then
		panel:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24,
			insets = { left = 6, right = 6, top = 6, bottom = 6 },
		})
	end
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	panel:Hide()
	table.insert(UISpecialFrames, "AHColdCallPanel")

	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	local cog = CreateFrame("Button", nil, panel) -- the yellow gear: opens the settings window (OPTIONS-MENUS.md)
	cog:SetSize(16, 16)
	cog:SetPoint("RIGHT", close, "LEFT", -4, 0)
	cog:SetNormalTexture("Interface\\AddOns\\AHColdCall\\media\\Gear")
	cog:SetHighlightTexture("Interface\\AddOns\\AHColdCall\\media\\Gear", "ADD")
	if cog.GetHighlightTexture and cog:GetHighlightTexture() then cog:GetHighlightTexture():SetAlpha(0.4) end
	Tooltip(cog, "Options", "The addon's settings. The same options are under Options > AddOns > AH Cold Call.")
	cog:SetScript("OnClick", function() CC.ToggleSettings() end)
	panel.cog = cog

	local title = Label(panel, "Cold call list", "GameFontNormal")
	title:SetPoint("TOPLEFT", 16, -14)

	-- Which list
	local prev = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	prev:SetSize(24, 20); prev:SetText("<")
	prev:SetPoint("TOPLEFT", 14, -34)
	local nextB = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	nextB:SetSize(24, 20); nextB:SetText(">")
	nextB:SetPoint("LEFT", prev, "RIGHT", 2, 0)
	local listName = Label(panel, "", "GameFontHighlight")
	listName:SetPoint("LEFT", nextB, "RIGHT", 8, 0)
	listName:SetWidth(210); listName:SetJustifyH("LEFT"); listName:SetWordWrap(false)
	local remove = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	remove:SetSize(70, 20); remove:SetText("Remove")
	remove:SetPoint("TOPRIGHT", -14, -34)
	Tooltip(remove, "Remove this list", "Deletes the saved list. Who you mailed is kept.")
	prev:SetScript("OnClick", function() current = current - 1; offset = 0; Refresh() end)
	nextB:SetScript("OnClick", function() current = current + 1; offset = 0; Refresh() end)
	remove:SetScript("OnClick", function()
		local _, key = CurrentList()
		if key then CC.RemoveList(key) end
	end)
	panel.listName, panel.prev, panel.next, panel.remove = listName, prev, nextB, remove
	local sentB = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	sentB:SetSize(80, 20)
	sentB:SetPoint("RIGHT", remove, "LEFT", -4, 0)
	Tooltip(sentB, "Sent offers", "Every offer mail sent: whether their listing was still up at the next scan, "
		.. "and whether they mailed back, sent the item COD or whispered you.")
	sentB:SetScript("OnClick", function()
		mode = (mode == "sent") and "sellers" or "sent"
		offset = 0
		Refresh()
	end)
	panel.sentButton = sentB

	-- Offer
	local pct = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	pct:SetSize(24, 24)
	pct:SetPoint("TOPLEFT", 12, -58)
	local pctLabel = Label(panel, "% off listing", "GameFontHighlightSmall")
	pctLabel:SetPoint("LEFT", pct, "RIGHT", 0, 0)
	local pctBox = EditBox(panel, 36)
	pctBox:SetPoint("LEFT", pctLabel, "RIGHT", 8, 0)
	pctBox:SetNumeric(true)
	pctBox:SetMaxLetters(3)

	local fixed = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	fixed:SetSize(24, 24)
	fixed:SetPoint("LEFT", pctBox, "RIGHT", 18, 0)
	local fixedLabel = Label(panel, "Fixed price each", "GameFontHighlightSmall")
	fixedLabel:SetPoint("LEFT", fixed, "RIGHT", 0, 0)
	local fixedBox = EditBox(panel, 90)
	fixedBox:SetPoint("LEFT", fixedLabel, "RIGHT", 8, 0)
	Tooltip(fixedBox, "Fixed price per unit", "Gold, or coins: 20, 20.5, 20g 50s, 75s.")

	local function SetMode(mode)
		db.priceMode = mode
		Refresh()
	end
	pct:SetScript("OnClick", function() SetMode("percent") end)
	fixed:SetScript("OnClick", function() SetMode("fixed") end)
	pctBox:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		db.percentOff = tonumber(self:GetText()) or 0
		db.priceMode = "percent"
		Refresh()
	end)
	fixedBox:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		local c = CC.ParseMoney(self:GetText())
		if c then db.fixedPrice = c end
		db.priceMode = "fixed"
		Refresh()
	end)
	panel.pct, panel.pctBox, panel.fixed, panel.fixedBox = pct, pctBox, fixed, fixedBox

	-- Message
	local msgLabel = Label(panel, "Listed", "GameFontHighlightSmall")
	msgLabel:SetPoint("TOPLEFT", 16, -88)
	msgLabel:SetWidth(44); msgLabel:SetJustifyH("LEFT")
	local msgBox = EditBox(panel, WIDTH - 90)
	msgBox:SetPoint("LEFT", msgLabel, "RIGHT", 8, 0)
	msgBox:SetMaxLetters(500)
	Tooltip(msgBox, "Mail to sellers still listed", "{item} the item, {price} your offer, {qty} units they list, {listed} their price "
		.. "each, {seller} their name. Clear the box to get the default back.")
	msgBox:SetScript("OnTextChanged", function(self, user)
		if user then db.template = self:GetText() end
	end)
	msgBox:SetScript("OnEditFocusLost", function(self)
		if self:GetText() == "" then db.template = CC.DEFAULT_TEMPLATE; self:SetText(db.template) end
	end)
	panel.msgBox = msgBox

	local goneLabel = Label(panel, "Gone", "GameFontHighlightSmall")
	goneLabel:SetPoint("TOPLEFT", 16, -112)
	goneLabel:SetWidth(44); goneLabel:SetJustifyH("LEFT")
	local goneBox = EditBox(panel, WIDTH - 90)
	goneBox:SetPoint("LEFT", goneLabel, "RIGHT", 8, 0)
	goneBox:SetMaxLetters(500)
	Tooltip(goneBox, "Mail to sellers no longer listed", "For sellers whose listing has fallen off since an "
		.. "earlier scan. Same fields as above. Clear the box to get the default back.")
	goneBox:SetScript("OnTextChanged", function(self, user)
		if user then db.goneTemplate = self:GetText() end
	end)
	goneBox:SetScript("OnEditFocusLost", function(self)
		if self:GetText() == "" then db.goneTemplate = CC.DEFAULT_GONE_TEMPLATE; self:SetText(db.goneTemplate) end
	end)
	panel.goneBox = goneBox

	-- Column headers
	local y = -138
	local cols = {
		{ "Seller", 16, 130 }, { "Qty", 150, 40 }, { "Listed each", 192, 80 }, { "Offer each", 276, 80 },
		{ "Left", 360, 40 },
	}
	panel.cols, panel.headers = cols, {}
	for k, c in ipairs(cols) do
		local h = Label(panel, c[1], "GameFontNormalSmall")
		h:SetPoint("TOPLEFT", c[2], y)
		h:SetWidth(c[3]); h:SetJustifyH("LEFT")
		panel.headers[k] = h
	end
	-- (0.6.0, S34) show and hide columns; Offers sent is a view of its own, with its own headings
	panel.columns = Columns.New({ id = "sellers", name = "Cold call list", win = panel, x = 3, y = y - 1, view = "sellers", viewCols = {
		sellers = { { key = 1, label = "Seller", x = 16, w = 130 }, { key = 2, label = "Qty", x = 150, w = 40 }, { key = 3, label = "Listed each", x = 192, w = 80 },
			{ key = 4, label = "Offer each", x = 276, w = 80 }, { key = 5, label = "Left", x = 360, w = 40 } },
		sent = { { key = 1, label = "Seller", x = 16, w = 130 }, { key = 2, label = "Item", x = 150, w = SENT_ITEM_W }, { key = 4, label = "Offer each", x = 276, w = 80 },
			{ key = 5, label = "Status", x = 360, w = 70 } },
	} })
	panel.columns:Head(panel.headers)

	-- Rows
	panel.rows = {}
	for i = 1, ROWS do
		local r = CreateFrame("Frame", nil, panel)
		r:SetSize(WIDTH - 28, ROW_H)
		r:SetPoint("TOPLEFT", 12, y - 14 - (i - 1) * ROW_H)
		r:EnableMouse(true)
		local fields = {}
		for k, c in ipairs(cols) do
			local fs = Label(r, "", "GameFontHighlightSmall")
			fs:SetPoint("LEFT", c[2] - 12, 0)
			fs:SetWidth(c[3]); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
			fields[k] = fs
		end
		r.fields = fields
		local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
		b:SetSize(52, 18)
		b:SetPoint("RIGHT", 0, 0)
		b:SetText("Mail")
		r.button = b
		b:SetScript("OnClick", function()
			if mode == "sent" then
				if r.sentIndex then CC.RemoveOutreach(r.sentIndex); Refresh() end
				return
			end
			local list = CurrentList()
			if list and r.entry then CC.ComposeMail(list, r.entry) end
		end)
		r:SetScript("OnEnter", function(self)
			if mode == "sent" then
				local e = self.sent
				if not e then return end
				local _, long = CC.OutreachStatus(e)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(e.seller, 1, 1, 1)
				GameTooltip:AddLine(string.format("%s%s: offered %s each (listed at %s)", e.itemName or "?",
					(e.quantity or 1) > 1 and (" x" .. e.quantity) or "", CC.MoneyText(e.offer), CC.MoneyText(e.listed)),
					nil, nil, nil, true)
				GameTooltip:AddLine("Sent " .. AgoText(e.sentAt) .. ".", 0.8, 0.8, 0.8, true)
				if e.lastSeenAt and e.lastSeenAt > e.sentAt and not e.goneAt then
					GameTooltip:AddLine("Still listed " .. AgoText(e.lastSeenAt) .. " (" .. (e.lastTimeLeft or "?") .. " left).",
						0.8, 0.8, 0.8, true)
				end
				GameTooltip:AddLine(long, 1, 0.82, 0, true)
				if e.codAt and e.codAmount then GameTooltip:AddLine("COD asked: " .. CC.MoneyText(e.codAmount), 1, 0.82, 0, true) end
				if e.replyAt and e.codAt then GameTooltip:AddLine("Also mailed: " .. (e.replySubject or ""), 0.8, 0.8, 0.8, true) end
				if e.whisperAt and (e.codAt or e.replyAt) then
					GameTooltip:AddLine("Also whispered: " .. (e.whisperText or ""), 0.8, 0.8, 0.8, true)
				end
				GameTooltip:AddLine("Scan the item again to see if their listing is still up. X removes this line.",
					0.6, 0.6, 0.6, true)
				GameTooltip:Show()
				return
			end
			local list, e = CurrentList(), self.entry
			if not (list and e) then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(e.seller, 1, 1, 1)
			GameTooltip:AddLine(string.format("%d listing%s, %d unit%s", e.listings, e.listings == 1 and "" or "s",
				e.quantity, e.quantity == 1 and "" or "s"), nil, nil, nil, true)
			if e.gone then
				GameTooltip:AddLine("No longer listed" .. (e.goneAt and (" (gone " .. AgoText(e.goneAt) .. ")") or "")
					.. ": sold or ran out. The mail uses the Gone message.", 1, 0.67, 0.2, true)
			end
			if e.shared then
				GameTooltip:AddLine("Shares a price row with other sellers: the units are theirs together.", 1, 0.8, 0.3, true)
			end
			local when = CC.WasContacted(e.seller, list.itemID)
			if when then
				GameTooltip:AddLine("Mailed " .. AgoText(when) .. ". Right-click to forget.", 0.3, 1, 0.3, true)
				local sent = CC.OutreachFor(e.seller, list.itemID)
				if sent then
					local _, long = CC.OutreachStatus(sent)
					GameTooltip:AddLine(long, 1, 0.82, 0, true)
				end
			end
			local _, body = CC.BuildMail(list, e)
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(body, 0.9, 0.9, 0.9, true)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		r:SetScript("OnMouseUp", function(self, button)
			local list = CurrentList()
			if mode == "sellers" and button == "RightButton" and list and self.entry then
				CC.ClearContacted(self.entry.seller, list.itemID)
				Refresh()
			end
		end)
		panel.columns:Row(fields)
		panel.rows[i] = r
	end
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		if CC.paused then return end
		offset = offset - delta * 3
		Refresh()
	end)

	-- Footer
	local skip = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	skip:SetSize(22, 22)
	skip:SetPoint("BOTTOMLEFT", 12, 10)
	local skipLabel = Label(panel, "Hide sellers already mailed", "GameFontHighlightSmall")
	skipLabel:SetPoint("LEFT", skip, "RIGHT", 0, 0)
	skip:SetScript("OnClick", function(self)
		db.skipContacted = self:GetChecked() and true or false
		offset = 0
		Refresh()
	end)
	panel.skip = skip
	local status = Label(panel, "", "GameFontDisableSmall")
	status:SetPoint("BOTTOMRIGHT", -16, 16)
	status:SetJustifyH("RIGHT")
	panel.status = status
end

-- The record of offers sent, newest first.
RefreshSent = function(outreach)
	panel.prev:Disable(); panel.next:Disable(); panel.remove:Disable()
	panel.listName:SetText("Offers sent")
	panel.columns:SetView("sent")
	panel.headers[2]:SetText("Item"); panel.headers[3]:SetText(""); panel.headers[5]:SetText("Status")
	panel.headers[2]:SetWidth(SENT_ITEM_W); panel.headers[5]:SetWidth(70)
	local total = #outreach
	local maxOffset = math.max(0, total - ROWS)
	if offset > maxOffset then offset = maxOffset end
	if offset < 0 then offset = 0 end
	local counts = { waiting = 0, answered = 0, gone = 0 }
	for _, e in ipairs(outreach) do
		if e.codAt or e.replyAt or e.whisperAt then counts.answered = counts.answered + 1
		elseif e.goneAt then counts.gone = counts.gone + 1
		else counts.waiting = counts.waiting + 1 end
	end
	for i, r in ipairs(panel.rows) do
		local idx = total - (i + offset) + 1
		local e = outreach[idx]
		r.entry = nil
		r.sent, r.sentIndex = e, e and idx or nil
		if e then
			r.fields[2]:SetWidth(SENT_ITEM_W); r.fields[5]:SetWidth(70)
			r.fields[1]:SetText(e.seller)
			r.fields[2]:SetText(e.itemName or "?")
			r.fields[3]:SetText("")
			r.fields[4]:SetText(CC.MoneyText(e.offer))
			r.fields[5]:SetText((CC.OutreachStatus(e)))
			r.button:SetSize(20, 18)
			r.button:SetText("X")
			r.button:Enable()
			r:Show()
		else
			r:Hide()
		end
	end
	panel.status:SetText(string.format("%d sent: %d answered, %d gone, %d waiting", total, counts.answered,
		counts.gone, counts.waiting))
end

Refresh = function()
	if not panel or not panel:IsShown() then return end
	local db = DB()
	local list = CurrentList()
	local n = #db.order

	panel.pct:SetChecked(db.priceMode ~= "fixed")
	panel.fixed:SetChecked(db.priceMode == "fixed")
	if not panel.pctBox:HasFocus() then panel.pctBox:SetText(tostring(db.percentOff or 0)) end
	if not panel.fixedBox:HasFocus() then panel.fixedBox:SetText(CC.MoneyText(db.fixedPrice)) end
	if not panel.msgBox:HasFocus() then panel.msgBox:SetText(db.template or CC.DEFAULT_TEMPLATE) end
	if not panel.goneBox:HasFocus() then panel.goneBox:SetText(db.goneTemplate or CC.DEFAULT_GONE_TEMPLATE) end
	panel.skip:SetChecked(db.skipContacted)

	if n > 1 then panel.prev:Enable(); panel.next:Enable() else panel.prev:Disable(); panel.next:Disable() end
	if current <= 1 then panel.prev:Disable() end
	if current >= n then panel.next:Disable() end
	if list then panel.remove:Enable() else panel.remove:Disable() end

	local outreach = db.outreach or {}
	panel.sentButton:SetText(mode == "sent" and "Sellers" or ("Sent (" .. #outreach .. ")"))
	if mode == "sent" then return RefreshSent(outreach) end
	panel.columns:SetView("sellers")
	panel.headers[2]:SetText("Qty"); panel.headers[3]:SetText("Listed each"); panel.headers[5]:SetText("Left")
	panel.headers[2]:SetWidth(panel.cols[2][3]); panel.headers[5]:SetWidth(panel.cols[5][3])
	for _, r in ipairs(panel.rows) do
		r.fields[2]:SetWidth(panel.cols[2][3]); r.fields[5]:SetWidth(panel.cols[5][3]); r.button:SetSize(52, 18)
		r.sent, r.sentIndex = nil, nil
	end

	local sellers = list and VisibleSellers(list) or {}
	local maxOffset = math.max(0, #sellers - ROWS)
	if offset > maxOffset then offset = maxOffset end
	if offset < 0 then offset = 0 end

	if list then
		panel.listName:SetText(string.format("%s  |cff999999(%d of %d, %s)|r", list.itemName, current, n,
			AgoText(list.scannedAt)))
	else
		panel.listName:SetText("|cff999999No lists yet: use Cold call list on an auction house item page.|r")
	end

	local atMailbox = AtMailbox()
	for i, r in ipairs(panel.rows) do
		local e = sellers[i + offset]
		r.entry = e
		if e then
			local mailed = CC.WasContacted(e.seller, list.itemID)
			local name = e.seller
			if mailed then name = "|cff55ff55" .. name .. "|r" elseif e.gone then name = "|cff999999" .. name .. "|r" end
			r.fields[1]:SetText(name)
			r.fields[2]:SetText(tostring(e.quantity) .. (e.shared and "*" or ""))
			r.fields[3]:SetText(CC.MoneyText(e.unitPrice))
			r.fields[4]:SetText(CC.MoneyText(CC.OfferFor(e.unitPrice)))
			r.fields[5]:SetText(e.gone and "|cffffaa33gone|r" or (e.timeLeft or "?"))
			r.button:SetText(mailed and "Again" or "Mail")
			if atMailbox then r.button:Enable() else r.button:Disable() end
			r:Show()
		else
			r:Hide()
		end
	end

	local parts = {}
	if list then
		parts[#parts + 1] = string.format("%d seller%s", #sellers, #sellers == 1 and "" or "s")
		local nGone = 0
		for _, e in ipairs(sellers) do if e.gone then nGone = nGone + 1 end end
		if nGone > 0 then parts[#parts + 1] = nGone .. " no longer listed" end
		if (list.unknownRows or 0) > 0 then parts[#parts + 1] = list.unknownRows .. " without a name" end
		if #sellers > ROWS then
			parts[#parts + 1] = string.format("%d-%d shown", offset + 1, math.min(#sellers, offset + ROWS))
		end
	end
	if not atMailbox then parts[#parts + 1] = "open a mailbox to send" end
	panel.status:SetText(table.concat(parts, ", "))
end
CC.RefreshMailPanel = Refresh

function CC.ToggleMailPanel(show)
	if not panel then Build() end
	if show == nil then show = not panel:IsShown() end
	if show and CC.paused then -- while paused the one window that opens is the settings
		CC.ToggleSettings(true)
		return
	end
	if show then
		panel:ClearAllPoints()
		if AtMailbox() then
			panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
		else
			panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end
		panel:Show()
		Refresh()
	else
		panel:Hide()
	end
end

-- The button on the mail window -----------------------------------------------------------------------------------

-- Right of the Inbox and Send Mail tabs, below the window's bottom edge, so it is there on both tabs and covers
-- nothing of the game's. A second click closes what it opened (S30); while paused that is the settings.
local opener
local function BuildOpener()
	if opener or not MailFrame then return end
	opener = CreateFrame("Button", "AHColdCallMailButton", MailFrame, "UIPanelButtonTemplate")
	opener:SetSize(120, 22)
	opener:SetPoint("TOPRIGHT", MailFrame, "BOTTOMRIGHT", -4, -2)
	opener:SetText("Open Cold Call")
	Tooltip(opener, "AH Cold Call", "Opens the cold call list beside the mailbox. Click again to close it.")
	opener:SetScript("OnClick", function()
		if CC.paused then CC.ToggleSettings() else CC.ToggleMailPanel() end
	end)
end
-- The mail window is there at login or, should the client load it on demand, once its own addon has loaded.
CC.On("PLAYER_LOGIN", BuildOpener)
CC.On("ADDON_LOADED", function(name) if name == "Blizzard_MailFrame" then BuildOpener() end end)

CC.OnListsChanged = function(newKey)
	if newKey then current = 1; offset = 0 end
	Refresh()
end

CC.On("MAIL_SHOW", function()
	if #DB().order > 0 then CC.ToggleMailPanel(true) end
end)
CC.On("MAIL_CLOSED", function()
	pending, sending = nil, nil
	if panel and panel:IsShown() then CC.ToggleMailPanel(false) end
end)
