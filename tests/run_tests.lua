-- Loads AH Cold Call the way the game does (every file the .toc lists, in order), then runs the checks.
local ROOT = ...
ROOT = ROOT or "."
_G.ROOT = ROOT
local W = dofile(ROOT .. "/tests/wow_stub.lua")

local ADDON = "AHColdCall"
local ns = {}
for line in io.lines(ROOT .. "/" .. ADDON .. "/" .. ADDON .. ".toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:match("^##") then
		local chunk = assert(loadfile(ROOT .. "/" .. ADDON .. "/" .. line))
		chunk(ADDON, ns)
	end
end
W.fire("ADDON_LOADED", ADDON)
W.fire("PLAYER_LOGIN")

local passed, failed = 0, 0
function check(cond, text)
	if cond then passed = passed + 1 else failed = failed + 1; print("FAIL " .. text) end
end
function eq(a, b, text)
	check(a == b, text .. " (got " .. tostring(a) .. ", expected " .. tostring(b) .. ")")
end

for _, f in ipairs({ "core_tests.lua", "scan_tests.lua", "mail_tests.lua", "tracker_tests.lua", "pause_tests.lua" }) do
	dofile(ROOT .. "/tests/" .. f)
end
AHColdCall.ToggleMailPanel(true)
for i = 1, 14 do table.insert(AHColdCallDB.outreach, { seller = "S" .. i, itemID = 1, itemName = "Cloth", offer = 5, listed = 6, quantity = 1, sentAt = time() }) end
assert(loadfile(ROOT .. "/tests/columns_tests.lua"))({ W = W, check = check, columns = ns.Columns,
	view = function(t, view) if t.view ~= view then t.win.sentButton:Click() end end })
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
