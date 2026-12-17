-- AH Cold Call: the off switch (research/OFF-SWITCH.md in usshadowop/wow_addon_notes, standard S13). Ticked, the
-- addon does nothing and no window of it opens, without disabling it in the AddOns list and without a /reload. The
-- flag is read first by the event dispatcher (CC.On), the scan button, the deep scan's ticks, the SendMail hook and
-- the panel. The settings stay within reach: the settings window, the Options > AddOns page, /coldcall pause.
local CC = AHColdCall

CC.paused = false
-- events a paused addon still takes: loading and saving, and the game saying a window closed
CC.PAUSE_OK = { ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_LOGOUT = true,
	AUCTION_HOUSE_CLOSED = true, MERCHANT_CLOSED = true, MAIL_CLOSED = true, BANKFRAME_CLOSED = true, TRADE_SKILL_CLOSE = true }

-- every top-level window of the addon but the settings window
CC.PAUSE_WINDOWS = { "AHColdCallPanel" }
local function Windows()
	local list = {}
	for _, name in ipairs(CC.PAUSE_WINDOWS) do if _G[name] then list[#list + 1] = _G[name] end end
	return list
end

local held = {} -- open when the pause began, opened again when it ends
function CC.SetPaused(on, quiet)
	on = on and true or false
	local db = CC.DB()
	if db then db.paused = on end
	if CC.paused == on then return end
	CC.paused = on
	if on then
		if CC.Stop then CC.Stop() end -- a list being read, a deep scan
		held = {}
		for _, f in ipairs(Windows()) do if f:IsShown() then held[#held + 1] = f; f:Hide() end end
		if not quiet then CC.Print("paused: nothing runs and no window opens until Pause is unticked (the settings, or /coldcall pause off).") end
	else
		for _, f in ipairs(held) do f:Show() end
		held = {}
		if not quiet then CC.Print("resumed.") end
	end
	if CC.RefreshSettings then CC.RefreshSettings() end -- the boxes in both places show the new value
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, event, name) -- (pause-exempt: this is the switch)
	if event == "ADDON_LOADED" then
		if name == "AHColdCall" and AHColdCallDB then CC.paused = AHColdCallDB.paused and true or false end
	elseif CC.paused then
		for _, f in ipairs(Windows()) do if f:IsShown() then f:Hide() end end
		CC.Print("is paused: nothing runs until Pause is unticked (/coldcall opens the settings; /coldcall pause off).")
	end
end)

-- the slash word: /coldcall pause [on | off]
function CC.PauseCommand(rest)
	local a = (rest or ""):lower():match("^%s*(%S*)")
	if a == "on" then CC.SetPaused(true)
	elseif a == "off" then CC.SetPaused(false)
	elseif a == "" then CC.SetPaused(not CC.paused)
	else CC.Print("/coldcall pause [on | off] (now " .. (CC.paused and "paused" or "running") .. ")") end
end
