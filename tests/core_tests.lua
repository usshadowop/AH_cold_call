local CC = AHColdCall
local db = CC.DB()

eq(CC.MoneyText(212000), "21g 20s", "money text drops zero parts")
eq(CC.MoneyText(213999), "21g 39s 99c", "money text, all parts")
eq(CC.MoneyText(0), "0c", "money text, nothing")
eq(CC.ParseMoney("20"), 200000, "plain number is gold")
eq(CC.ParseMoney("20.5"), 205000, "decimal gold")
eq(CC.ParseMoney("20g 50s"), 205000, "gold and silver")
eq(CC.ParseMoney("20g50s3c"), 205003, "packed coins")
eq(CC.ParseMoney("75s"), 7500, "silver only")
eq(CC.ParseMoney("abc"), nil, "nonsense is not money")
eq(CC.ParseMoney("20x"), nil, "unknown unit is not money")

db.priceMode, db.percentOff = "percent", 15
eq(CC.OfferFor(212000), 180200, "15% off 21g 20s, rounded down to silver")
eq(CC.OfferFor(999), 849, "under a gold keeps copper")
db.percentOff = 150
eq(CC.OfferFor(212000), 0, "percent is capped at 100")
db.priceMode, db.fixedPrice = "fixed", 180000
eq(CC.OfferFor(999999), 180000, "fixed price ignores the listing")
db.priceMode, db.percentOff = "percent", 15

local list = { itemName = "Blueprint: Spinning Wheel", itemID = 1, rows = {} }
local s, b = CC.BuildMail(list, { seller = "Grumbo-Testrealm", unitPrice = 212000, quantity = 1 })
eq(b, "Hi, if your Blueprint: Spinning Wheel doesn't sell on the AH I'd be up for buying it from you COD for 18g 2s.",
	"default message, one unit")
eq(s, "Your Blueprint: Spinning Wheel on the AH", "default subject")
local _, b2 = CC.BuildMail(list, { seller = "Grumbo", unitPrice = 212000, quantity = 4 })
check(b2:find("COD for 18g 2s each%.$") ~= nil, "several units get 'each': " .. b2)
db.template = "Hey {seller}, {qty}x {item} listed at {listed}? {price}"
local _, b3 = CC.BuildMail(list, { seller = "Grumbo-Testrealm", unitPrice = 212000, quantity = 4 })
eq(b3, "Hey Grumbo, 4x Blueprint: Spinning Wheel listed at 21g 20s? 18g 2s each", "template fields, realm cut from name")
db.template = CC.DEFAULT_TEMPLATE

-- grouping
local g = CC.Sellers({ rows = {
	{ seller = "B", quantity = 1, unitPrice = 300 }, { seller = "A", quantity = 2, unitPrice = 200, timeLeft = "Long" },
	{ seller = "A", quantity = 1, unitPrice = 100, timeLeft = "Short" }, { seller = "C", quantity = 5, unitPrice = 100 },
} })
eq(#g, 3, "three sellers")
eq(g[1].seller, "A", "cheapest first, ties by name")
eq(g[1].quantity, 3, "units add up")
eq(g[1].listings, 2, "listings counted")
eq(g[1].timeLeft, "Short", "time left of the cheapest listing")
eq(g[3].seller, "B", "dearest last")
