-- (0.4.0) Pause (Pause.lua): the owner's off switch for every addon (research/OFF-SWITCH.md in wow_addon_notes).
-- Ticked, the addon does nothing and no window opens, without disabling it in the AddOns list and without a /reload.
local CC = AHColdCall
local W = WOWSTUB
local db = CC.DB()

-- the settings: first section Pause, its box the first option, in the window and on the Options > AddOns page
check(CC.paused == false and db.paused == false, "running to start with")
check(CC.OPTIONS[1].section == "Pause" and CC.OPTIONS[2].key == "paused", "the first section is Pause and its box the first option")
check(#W.settings.addOn == 1 and W.settings.addOn[1].name == "AH Cold Call", "a page is registered under Options > AddOns")
CC.ToggleSettings(true)
check(AHColdCallSettingsFrame:IsShown(), "the cog's settings window opens")
CC.ToggleSettings(false)

-- a list being read at the auction house, the panel open at the mailbox
W.items[300] = { name = "Linen Cloth" }
W.ah.items[300] = { pageSize = 2, rows = {
	{ auctionID = 31, owners = { "Pa" }, quantity = 1, buyoutAmount = 100 },
	{ auctionID = 32, owners = { "Pb" }, quantity = 1, buyoutAmount = 200 },
	{ auctionID = 33, owners = { "Pc" }, quantity = 1, buyoutAmount = 300 },
} }
W.openItemPage(300, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
check(CC.IsScanning(), "a list is being read (more pages to come)")
W.openMailbox()
check(AHColdCallPanel:IsShown(), "the mailbox panel is open")

W.slash("pause")
check(CC.paused == true and db.paused == true, "/coldcall pause: paused, and saved so a /reload keeps it")
check(not CC.IsScanning(), "the list being read stopped")
check(db.lists["300:0:0"] == nil, "and was not saved half-done")
check(not AHColdCallPanel:IsShown(), "the panel hid")
check(W.lastChat("paused") ~= nil, "it says so in chat")
local requests = W.ah.requests
W.run(3)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
check(not CC.IsScanning() and W.ah.requests == requests, "the Cold call list button does nothing while paused")
W.closeMailbox(); W.openMailbox()
check(not AHColdCallPanel:IsShown(), "the mailbox opening pops no panel")
W.slash("show")
check(not AHColdCallPanel:IsShown() and W.lastChat("/coldcall pause off") ~= nil, "/coldcall show is refused and says how to resume")
W.slash("")
check(AHColdCallSettingsFrame:IsShown(), "a bare /coldcall opens the settings")
AHColdCallSettingsFrame:Hide()
CC.ToggleMailPanel(true)
check(not AHColdCallPanel:IsShown() and AHColdCallSettingsFrame:IsShown(), "asked to open, the panel stays shut and the settings open instead")
AHColdCallSettingsFrame:Hide()
-- a 'closed' event still gets through: nothing believes the mailbox open on resume
local outreachBefore = #db.outreach
SendMail("Pa", "s", "b"); W.fire("MAIL_SEND_SUCCESS")
check(#db.outreach == outreachBefore, "a mail sent while paused is not noted")
W.closeMailbox()

-- resume from the settings box
for _, o in ipairs(CC.OPTIONS) do if o.key == "paused" then o.set(false) end end
check(CC.paused == false and db.paused == false, "unticking Pause resumes")
check(AHColdCallPanel:IsShown(), "the panel that was open comes back")
check(W.lastChat("resumed") ~= nil, "and it says so")
CC.ToggleMailPanel(false)
W.slash("pause on"); W.slash("pause off")
check(CC.paused == false, "pause on / pause off")

-- every OnEvent and OnUpdate handler, hook and binding of the addon asks CC.paused first, or says why not
local bad = {}
for line in io.lines(ROOT .. "/AHColdCall/AHColdCall.toc") do
	local file = line:gsub("\r", ""):match("^%s*([%w_%-]+%.lua)%s*$")
	if file and file ~= "Pause.lua" then
		local fh = io.open(ROOT .. "/AHColdCall/" .. file)
		local text = fh:read("*a"); fh:close()
		local lines = {}
		for l in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
		for i, l in ipairs(lines) do
			local site = (l:find('SetScript%("OnEvent"') or l:find('SetScript%("OnUpdate"') or l:find("hooksecurefunc%(")
				or l:find("^function AHColdCall_%w+Pressed")) and not l:match("^%s*%-%-") and not l:find('SetScript%("OnUpdate", nil%)')
			if site and not l:find("pause-exempt", 1, true) then
				local near = table.concat(lines, "\n", i, math.min(#lines, i + 3))
				if not near:find("CC.paused", 1, true) then bad[#bad + 1] = file .. ":" .. i end
			end
		end
	end
end
check(#bad == 0, "every handler, hook and binding is guarded or marked pause-exempt: " .. table.concat(bad, ", "))
