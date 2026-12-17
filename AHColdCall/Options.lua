-- AH Cold Call: the settings, in two places that match (research/OPTIONS-MENUS.md in usshadowop/wow_addon_notes):
-- the addon's own settings window (the cog on the mailbox panel, /coldcall settings) and a page under Options >
-- AddOns. Both are laid out by the one builder below from CC.OPTIONS, so they cannot drift apart. Every option
-- has a "?" icon with a tooltip. The version shows at the top of the window and nowhere else.
local CC = AHColdCall

-- The list both places are built from: a section header, then its options.
CC.OPTIONS = {
	{ section = "Pause" },
	{ key = "paused", label = "Pause AH Cold Call",
		help = "Ticked, the addon does nothing: no Cold call list button works, no list is read, no mail is noted and "
			.. "the mailbox panel stays shut, until you untick it. Nothing is disabled in the AddOns list and no /reload "
			.. "is needed. While paused, /coldcall opens this window and /coldcall pause off resumes.",
		get = function() return CC.paused end,
		set = function(v) CC.SetPaused(v) end },
}

local boxes = {} -- every tick box made, in both places, so a change in one shows in the other

local function Help(parent, anchor, text)
	local h = CreateFrame("Button", nil, parent)
	h:SetSize(16, 16)
	h:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
	h:SetNormalTexture("Interface\\common\\help-i")
	h:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(text, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	h:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return h
end

-- Lays out every section and option under parent, starting y pixels below its top left. Returns the height used.
local function Build(parent, y)
	for _, o in ipairs(CC.OPTIONS) do
		if o.section then
			local h = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
			h:SetPoint("TOPLEFT", 16, y)
			h:SetText(o.section)
			y = y - 26
		else
			local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
			b:SetSize(26, 26)
			b:SetPoint("TOPLEFT", 16, y + 4)
			local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			label:SetPoint("LEFT", b, "RIGHT", 2, 0)
			label:SetText(o.label)
			Help(parent, label, o.help)
			b.option = o
			b:SetChecked(o.get())
			b:SetScript("OnClick", function(self) o.set(self:GetChecked() and true or false) end)
			boxes[#boxes + 1] = b
			y = y - 28
		end
	end
	return -y
end

function CC.RefreshSettings()
	for _, b in ipairs(boxes) do b:SetChecked(b.option.get()) end
end

-- The addon's own window ------------------------------------------------------------------------------------------

local win
local function Window()
	if win then return win end
	win = CreateFrame("Frame", "AHColdCallSettingsFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	win:SetFrameStrata("DIALOG")
	if win.SetBackdrop then
		win:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24,
			insets = { left = 6, right = 6, top = 6, bottom = 6 },
		})
	end
	win:SetPoint("CENTER")
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:SetScript("OnShow", CC.RefreshSettings)
	win:Hide()
	table.insert(UISpecialFrames, "AHColdCallSettingsFrame")

	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	local title = win:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("AH Cold Call settings")
	local ver = win:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	ver:SetPoint("LEFT", title, "RIGHT", 8, 0)
	ver:SetText("v" .. tostring(CC.version))

	local used = Build(win, -40)
	win:SetSize(380, used + 24)
	return win
end

function CC.ToggleSettings(show)
	local w = Window()
	if show == nil then show = not w:IsShown() end
	if show then w:Show() else w:Hide() end
end

-- The page under Options > AddOns ---------------------------------------------------------------------------------

CC.On("ADDON_LOADED", function(name)
	if name ~= "AHColdCall" or not Settings or not Settings.RegisterCanvasLayoutCategory then return end
	local page = CreateFrame("Frame")
	page.OnRefresh = CC.RefreshSettings
	local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("AH Cold Call")
	Build(page, -44)
	local category = Settings.RegisterCanvasLayoutCategory(page, "AH Cold Call")
	Settings.RegisterAddOnCategory(category)
	CC.settingsCategory = category
end)
