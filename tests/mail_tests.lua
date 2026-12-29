local CC = AHColdCall
local W = WOWSTUB
local db = CC.DB()

db.priceMode, db.percentOff = "percent", 15
-- Start the spinning wheel list afresh (no sellers carried over from the deep scan), on top.
CC.RemoveList("100:0:0")
W.openItemPage(100, false)
W.ah.items[100].rows[4].owners = {}
W.findButton(AuctionHouseFrame.ItemBuyFrame, "Cold call list"):Click()
eq(db.order[1], "100:0:0", "spinning wheel list on top")

W.openMailbox()
local panel = AHColdCallPanel
check(panel and panel:IsShown(), "panel opens with the mailbox")
local row1 = panel.rows[1]
eq(row1.entry.seller, "Bidonly", "cheapest seller first")
local row2 = panel.rows[2]
eq(row2.entry.seller, "Grumbo", "then Grumbo")
eq(row2.fields[2]:GetText(), "3", "Grumbo's units added up")
eq(row2.fields[3]:GetText(), "21g 20s", "Grumbo's cheapest listing")
eq(row2.fields[4]:GetText(), "18g 2s", "15% off")
eq(row2.fields[5]:GetText(), "Long", "time left on the cheapest")
eq(panel.rows[3].entry.seller, "Ann", "grouped sellers next, by name")
eq(panel.rows[3].fields[2]:GetText(), "1", "one unit each, no star")
check(not panel.rows[7]:IsShown(), "only six sellers")

row2.button:Click()
eq(W.mailTab, 2, "switched to Send Mail")
eq(SendMailNameEditBox:GetText(), "Grumbo", "recipient")
eq(SendMailSubjectEditBox:GetText(), "Your Blueprint: Spinning Wheel on the AH", "subject")
eq(SendMailBodyEditBox:GetText(),
	"Hi, if your Blueprint: Spinning Wheel doesn't sell on the AH I'd be up for buying it from you COD for 18g 2s each.",
	"body")
check(not CC.WasContacted("Grumbo", 100), "not marked before it is sent")
eq(#W.mailSent, 0, "the addon sends nothing itself")

-- the player presses Send
SendMail(SendMailNameEditBox:GetText(), SendMailSubjectEditBox:GetText(), SendMailBodyEditBox:GetText())
W.run(1)
check(CC.WasContacted("Grumbo", 100), "marked once the mail went out")
eq(panel.rows[2].button:GetText(), "Again", "button says Again")

-- a failed send marks nothing
panel.rows[1].button:Click()
W.mailFails = true
SendMail(SendMailNameEditBox:GetText(), "x", "y")
W.run(1)
check(not CC.WasContacted("Bidonly", 100), "failed mail not marked")
W.mailFails = false

-- mail to someone else after filling in does not mark the seller
panel.rows[3].button:Click()
SendMail("Somebodyelse", "x", "y")
W.run(1)
check(not CC.WasContacted(panel.rows[3].entry.seller, 100), "other recipient not marked")

-- fixed price
panel.fixedBox:SetText("19g 50s")
panel.fixedBox:GetScript("OnTextChanged")(panel.fixedBox, true)
eq(db.priceMode, "fixed", "typing a fixed price picks fixed")
eq(db.fixedPrice, 195000, "fixed price saved")
eq(panel.rows[2].fields[4]:GetText(), "19g 50s", "offer shows the fixed price")
panel.pctBox:SetText("25")
panel.pctBox:GetScript("OnTextChanged")(panel.pctBox, true)
eq(db.priceMode, "percent", "typing a percent picks percent")
eq(panel.rows[2].fields[4]:GetText(), "15g 90s", "25% off 21g 20s")

-- hide sellers already mailed
panel.skip:SetChecked(true)
panel.skip:Click()
eq(panel.rows[2].entry and panel.rows[2].entry.seller, "Ann", "Grumbo hidden once mailed")
panel.skip:SetChecked(false)
panel.skip:Click()

-- away from the mailbox the buttons are off
W.closeMailbox()
check(not panel:IsShown(), "panel closes with the mailbox")
CC.ToggleMailPanel(true)
eq(panel.rows[1].button.enabled, false, "Mail is off away from the mailbox")
CC.ToggleMailPanel(false)

-- lists can be switched and removed
W.openMailbox()
local n = #db.order
panel.next:Click()
check(panel.listName:GetText():find("2 of " .. n) ~= nil, "second list shown: " .. panel.listName:GetText())
panel.remove:Click()
eq(#db.order, n - 1, "list removed")
W.closeMailbox()

-- (0.5.0) the Open Cold Call button on the mail window
local opener = W.findButton(MailFrame, "Open Cold Call")
check(opener ~= nil, "the mail window has an Open Cold Call button")
local savedOrder = db.order
db.order = {}
W.openMailbox()
check(not panel:IsShown(), "with no list the panel does not open by itself")
opener:Click()
check(panel:IsShown(), "the button opens it")
opener:Click()
check(not panel:IsShown(), "a second click closes it")
W.closeMailbox()
db.order = savedOrder
W.openMailbox()
check(panel:IsShown(), "with a list it still opens by itself")
opener:Click()
check(not panel:IsShown(), "and the button closes it")
CC.SetPaused(true, true)
opener:Click()
check(not panel:IsShown() and AHColdCallSettingsFrame:IsShown(), "paused, the button opens the settings, not the panel")
opener:Click()
check(not AHColdCallSettingsFrame:IsShown(), "and a second click closes them")
CC.SetPaused(false, true)
W.closeMailbox()
