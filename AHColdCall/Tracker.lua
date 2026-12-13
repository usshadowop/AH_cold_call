-- AH Cold Call: the record of offers sent. Each mail that the game confirms as sent becomes an entry; later events
-- fill it in:
--   * a new Cold call list of the same item shows whether the seller's listing is still up or gone (sold or ran
--     out: the auction house does not say which),
--   * a mail from the seller in the inbox after the offer went out (with COD and an item attached: they took it),
--   * a whisper from the seller.
local CC = AHColdCall

local function DB() return CC.DB() end

local function Short(name) return name and (name:match("^[^-]+") or name):lower() or nil end
local function SameName(a, b) return a and b and Short(a) == Short(b) end
CC.SameName = SameName

-- Newest entry for a seller (and item, when given), or nil.
function CC.OutreachFor(seller, itemID)
	local list = DB().outreach
	for i = #list, 1, -1 do
		local e = list[i]
		if SameName(e.seller, seller) and (not itemID or e.itemID == itemID) then return e, i end
	end
end

-- info: seller, itemID, itemName, offer, listed, quantity, timeLeft, subject.
function CC.RecordSent(info)
	local e = {
		seller = info.seller, itemID = info.itemID, itemName = info.itemName, offer = info.offer,
		listed = info.listed, quantity = info.quantity, subject = info.subject,
		sentAt = time(), lastSeenAt = time(), lastTimeLeft = info.timeLeft,
	}
	table.insert(DB().outreach, e)
	CC.MarkContacted(info.seller, info.itemID)
	return e
end

function CC.RemoveOutreach(index)
	table.remove(DB().outreach, index)
end

-- What happened, most telling first. Returns a short word for the list and a longer line for the tooltip.
function CC.OutreachStatus(e)
	if e.codAt then return "|cff55ff55COD in|r", "They sent it COD (in your inbox)." end
	if e.replyAt then return "|cff55ff55Replied|r", "Mail from them: " .. (e.replySubject or "") end
	if e.whisperAt then return "|cff55ff55Whisper|r", "Whispered you: " .. (e.whisperText or "") end
	if e.goneAt then
		return "|cffffaa33Gone|r", "Their listing was gone in a later scan (sold or ran out; the game does not say which)."
	end
	return "Waiting", "Still listed when last scanned."
end

-- A new list of an item: is each mailed seller still listing it? Only a complete list can say someone is gone.
function CC.CheckListAgainstOutreach(list)
	local now = time()
	for _, e in ipairs(DB().outreach) do
		if e.itemID == list.itemID and not e.goneAt and list.scannedAt >= e.sentAt then
			local seen
			for _, row in ipairs(list.rows) do
				if not row.gone and SameName(row.seller, e.seller) then seen = row; break end
			end
			if seen then
				e.lastSeenAt, e.lastTimeLeft = now, seen.timeLeft
			elseif list.complete and (list.unknownRows or 0) == 0 then
				e.goneAt = now
			end
		end
	end
end

-- Inbox ---------------------------------------------------------------------------------------------------------
-- A mail's arrival is worked out from its days left: player mail keeps 30 days, COD mail 3 [unverified on Forever].

local MAIL_DAYS, COD_DAYS = 30, 3

function CC.ScanInbox()
	if not GetInboxNumItems then return end
	local now = time()
	local outreach = DB().outreach
	if #outreach == 0 then return end
	for i = 1, GetInboxNumItems() do
		local _, _, sender, subject, _, cod, daysLeft, itemCount = GetInboxHeaderInfo(i)
		if sender and daysLeft then
			local isCod = (cod or 0) > 0
			local arrived = now - ((isCod and COD_DAYS or MAIL_DAYS) - daysLeft) * 86400
			for _, e in ipairs(outreach) do
				if SameName(sender, e.seller) and arrived >= e.sentAt - 3600 then
					if isCod and (itemCount or 0) > 0 then
						e.codAt = e.codAt or now
						e.codAmount = cod
					elseif not e.replyAt then
						e.replyAt, e.replySubject = now, subject
					end
				end
			end
		end
	end
end

CC.On("MAIL_SHOW", function() CC.ScanInbox() end)
CC.On("MAIL_INBOX_UPDATE", function()
	CC.ScanInbox()
	if CC.RefreshMailPanel then CC.RefreshMailPanel() end
end)

-- Whispers ----------------------------------------------------------------------------------------------------------

CC.On("CHAT_MSG_WHISPER", function(text, sender)
	local e = CC.OutreachFor(sender)
	if e and time() - e.sentAt < MAIL_DAYS * 86400 then
		if issecretvalue and issecretvalue(text) then text = "(text hidden by the game)" end
		e.whisperAt, e.whisperText = time(), text
	end
end)
