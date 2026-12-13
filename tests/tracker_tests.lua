local CC = AHColdCall
local W = WOWSTUB
local db = CC.DB()

-- The mail tests sent one offer (Grumbo, spinning wheel).
eq(#db.outreach, 1, "one offer recorded")
local g = db.outreach[1]
eq(g.seller, "Grumbo", "recorded seller")
eq(g.itemName, "Blueprint: Spinning Wheel", "recorded item")
eq(g.offer, 180200, "recorded offer (15% off 21g 20s)")
eq(g.listed, 212000, "recorded listing price")
check(g.subject:find("Spinning Wheel") ~= nil, "recorded subject")
eq((CC.OutreachStatus(g)), "Waiting", "waiting at first")

-- Send a second offer: Zekka (a realm name)
db.priceMode, db.percentOff = "percent", 10
W.openItemPage(100, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
W.openMailbox()
local panel = AHColdCallPanel
local zrow
for _, r in ipairs(panel.rows) do local e = rawget(r, "entry"); if e and e.seller == "Zekka-Otherrealm" then zrow = r end end
zrow.button:Click()
SendMail(SendMailNameEditBox:GetText(), SendMailSubjectEditBox:GetText(), SendMailBodyEditBox:GetText())
W.run(1)
eq(#db.outreach, 2, "second offer recorded")
local z = db.outreach[2]

-- the sent view
panel.sentButton:Click()
eq(panel.headers[5]:GetText(), "Status", "sent view headers")
eq(panel.rows[1].fields[1]:GetText(), "Zekka-Otherrealm", "newest first")
eq(panel.rows[2].fields[1]:GetText(), "Grumbo", "then the older one")
check(panel.status:GetText():find("2 sent") ~= nil, "sent count: " .. panel.status:GetText())
panel.sentButton:Click()
eq(panel.headers[5]:GetText(), "Left", "back to sellers")
W.closeMailbox()

-- a later full scan without Grumbo: gone; Zekka still there
W.run(60)
local rows = W.ah.items[100].rows
local keep = {}
for _, r in ipairs(rows) do
	local o = r.owners[1]
	if o and o ~= "Grumbo" then keep[#keep + 1] = r end -- (a nameless row would stop "gone": the seller could hide in it)
end
W.ah.items[100] = { rows = keep }
W.ah.given = {}
W.openItemPage(100, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
check(g.goneAt ~= nil, "Grumbo's listing gone after a complete scan")
eq(z.goneAt, nil, "Zekka still listed")
check(z.lastSeenAt > z.sentAt, "Zekka seen again")
eq((CC.OutreachStatus(g)), "|cffffaa33Gone|r", "gone status")

-- an incomplete scan never says gone
W.items[103] = { name = "Plans: Something" }
local pr = {}
for i = 1, 4 do pr[i] = { auctionID = 50 + i, owners = { "P" .. i }, quantity = 1, buyoutAmount = 1000, timeLeft = 2 } end
W.ah.items[103] = { rows = pr }
W.openItemPage(103, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
CC.RecordSent({ seller = "P4", itemID = 103, itemName = "Plans: Something", offer = 900, listed = 1000, quantity = 1 })
local p4 = db.outreach[3]
W.run(10)
W.ah.items[103] = { rows = { pr[1], pr[2], pr[3], pr[4] }, pageSize = 1 }
W.ah.given = {}
W.ah.ready = false   -- the gate never opens: the scan saves what it has after its timeout
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
W.run(25)
W.ah.ready = true
eq(p4.goneAt, nil, "an incomplete scan does not mark gone")

-- replies in the inbox
W.inbox = {
	{ sender = "Zekka", subject = "Re: Your Blueprint", daysLeft = 29.99 },          -- arrived just now
	{ sender = "Grumbo", subject = "old mail", daysLeft = 20 },                        -- 10 days ago: before the offer
}
W.openMailbox()
check(z.replyAt ~= nil, "Zekka's reply found (realm dropped from the name)")
eq(z.replySubject, "Re: Your Blueprint", "reply subject")
eq(g.replyAt, nil, "mail from before the offer is not a reply")
eq((CC.OutreachStatus(z)), "|cff55ff55Replied|r", "replied status")
W.closeMailbox()

-- COD with the item
W.inbox = { { sender = "Grumbo", subject = "Blueprint: Spinning Wheel", daysLeft = 2.99, cod = 180200, itemCount = 1 } }
W.openMailbox()
check(g.codAt ~= nil, "COD mail found")
eq(g.codAmount, 180200, "COD amount kept")
eq((CC.OutreachStatus(g)), "|cff55ff55COD in|r", "COD beats gone")
W.closeMailbox()

-- whisper
W.fire("CHAT_MSG_WHISPER", "how about 19g?", "P4-Testrealm")
eq(p4.whisperText, "how about 19g?", "whisper kept")
eq((CC.OutreachStatus(p4)), "|cff55ff55Whisper|r", "whisper status")
W.fire("CHAT_MSG_WHISPER", "hi", "Stranger")
eq(#db.outreach, 3, "whisper from someone not mailed changes nothing")

-- removing a line from the sent view
W.openMailbox()
panel.sentButton:Click()
eq(panel.rows[1].fields[1]:GetText(), "P4", "newest first")
panel.rows[1].button:Click()
eq(#db.outreach, 2, "X removes the line")
panel.sentButton:Click()
W.closeMailbox()

-- Sellers whose listings fell off stay in the list, marked gone, with their own message.
local list = db.lists["100:0:0"]
local gone
for _, e in ipairs(CC.Sellers(list)) do if e.seller == "Grumbo" then gone = e end end
check(gone ~= nil, "Grumbo kept in the list after falling off")
eq(gone and gone.gone, true, "Grumbo marked gone")
eq(CC.Sellers(list)[#CC.Sellers(list)].seller, "Grumbo", "gone sellers listed last")
local _, body = CC.BuildMail(list, gone)
check(body:find("^Hi, if you don't want to re%-list your Blueprint: Spinning Wheel") ~= nil, "gone message: " .. body)
local live = CC.Sellers(list)[1]
local _, body2 = CC.BuildMail(list, live)
check(body2:find("doesn't sell on the AH") ~= nil, "listed sellers keep the first message")
W.ah.given = {}
W.openItemPage(100, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()   -- puts this list on top; Grumbo still gone
list = db.lists["100:0:0"]
for _, e in ipairs(CC.Sellers(list)) do if e.seller == "Grumbo" then gone = e end end
eq(gone.gone, true, "still gone after another scan without him")
W.openMailbox()
local panel2 = AHColdCallPanel
local grow
for _, r in ipairs(panel2.rows) do local e = rawget(r, "entry"); if e and e.seller == "Grumbo" then grow = r end end
check(grow ~= nil, "gone seller shown on the panel")
eq(grow.fields[5]:GetText(), "|cffffaa33gone|r", "Left column says gone")
eq(grow.button.enabled, true, "gone seller can still be mailed")
grow.button:Click()
check(SendMailBodyEditBox:GetText():find("re%-list") ~= nil, "the filled-in mail uses the gone message")
check(panel2.status:GetText():find("1 no longer listed") ~= nil, "status counts gone: " .. panel2.status:GetText())
W.closeMailbox()

-- Back on the AH: listed again -> no longer gone
table.insert(W.ah.items[100].rows, { auctionID = 99, owners = { "Grumbo" }, quantity = 1, buyoutAmount = 230000, timeLeft = 3 })
W.ah.given = {}
W.openItemPage(100, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
for _, e in ipairs(CC.Sellers(db.lists["100:0:0"])) do if e.seller == "Grumbo" then gone = e end end
eq(gone.gone, false, "relisted seller is live again")
eq(gone.listings, 1, "old gone row not carried over a live seller")

-- An incomplete scan carries old rows over without marking them gone
local key = "103:0:0"
local before = #CC.Sellers(db.lists[key])
W.ah.items[103] = { rows = { pr[1] }, pageSize = 1 }
W.ah.items[103].rows[2] = pr[2]
W.ah.given = {}
W.ah.ready = false
W.openItemPage(103, false)
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
W.run(25)
W.ah.ready = true
local nGone = 0
for _, e in ipairs(CC.Sellers(db.lists[key])) do if e.gone then nGone = nGone + 1 end end
eq(#CC.Sellers(db.lists[key]), before, "incomplete scan keeps every seller")
eq(nGone, 0, "incomplete scan marks nobody gone")
