-- Items, recipes, abilities, documents, achievements and cosmetics.
local Items = {}

-- `use` names what happens when the item is used. Items without it are parts.
Items.List = {
	Meal = { name = "Canned meal", use = "food", hunger = 45 },
	Bar = { name = "Ration bar", use = "food", hunger = 25 },
	Water = { name = "Water", use = "food", hunger = 12, energy = 35 },
	Bandage = { name = "Bandage", use = "heal", heal = 40 },
	Antidote = { name = "Antidote", use = "cure" },
	Syringe = { name = "Antidote syringe", hint = "Use it on a fallen teammate" },
	Pills = { name = "Calming pills", use = "calm" },
	TestKit = { name = "Food test kit", use = "test" },
	Decoy = { name = "Noise decoy", use = "decoy" },
	Serum = { name = "Experimental serum", use = "upgrade" },
	Battery = { name = "Battery", use = "battery" },
	Crowbar = { name = "Crowbar", hint = "Makes your attacks hit harder" },
	Keycard = { name = "Keycard", hint = "Opens restricted doors" },
	Cloth = { name = "Cloth" },
	Chemicals = { name = "Chemicals" },
	Scrap = { name = "Scrap metal" },
	Wire = { name = "Wire" },
}

Items.Recipes = {
	{ makes = "Bandage", from = { "Cloth", "Chemicals" } },
	{ makes = "Antidote", from = { "Chemicals", "Chemicals", "Water" } },
	{ makes = "Syringe", from = { "Antidote", "Scrap" } },
	{ makes = "TestKit", from = { "Chemicals", "Wire" } },
	{ makes = "Decoy", from = { "Battery", "Wire" } },
	{ makes = "Crowbar", from = { "Scrap", "Scrap", "Cloth" } },
}

-- What each kind of place holds, with its weight in the draw.
Items.Loot = {
	Food = { Meal = 4, Bar = 5, Water = 5 },
	Medical = { Bandage = 4, Chemicals = 5, Antidote = 2, Syringe = 1, Pills = 3, Cloth = 3 },
	Tools = { Scrap = 5, Wire = 4, Battery = 4, Cloth = 3, Crowbar = 1 },
	Lab = { Chemicals = 5, Serum = 2, Wire = 2, Syringe = 1, Pills = 1 },
}

Items.Abilities = {
	Strength = { name = "Super Strength", time = 15, cooldown = 45, strain = 24, text = "Hit three times harder. Tears muscle." },
	Speed = { name = "Super Speed", time = 8, cooldown = 45, strain = 12, text = "Outrun anything. Do not hit a wall." },
	Forcefield = { name = "Forcefield", time = 10, daily = true, strain = 8, text = "Blocks all damage. Once a day." },
	Agility = { name = "Enhanced Agility", time = 20, cooldown = 45, strain = 18, text = "Leap far higher and dodge blows." },
}
Items.AbilityNames = { "Strength", "Speed", "Forcefield", "Agility" }

Items.Documents = {
	{ title = "Shipping note", text = "Four crates, Wonderlight Park to Gate Four. Marked 'live'. Signed with a drawing of a mask." },
	{ title = "Trial 1", text = "Strength serum holds for fifteen seconds. Muscle fibre tears soon after. Subject asked for a doctor. Subject was the doctor." },
	{ title = "Trial 9", text = "Speed serum is a success. Corridor walls need padding." },
	{ title = "Kitchen memo", text = "Do not eat from the open trays. Night shift is testing doses on staff again." },
	{ title = "Post-mortem procedure", text = "You have about ninety seconds to give the syringe. After that, close the door and do not open it, whatever it says." },
	{ title = "Visitor log", text = "The same visitor every spring for twenty years. No name. 'He says he is here to see the new acts.'" },
	{ title = "Child's drawing", text = "A tent, a tall man, four small figures. On the back: they went in and the show never finished." },
	{ title = "Power schedule", text = "The capsules are held by the main supply only. There is no backup. We asked for one. Twice." },
	{ title = "Escape report", text = "Subject 0 left through the vents on day ten. Search called off. If he is alive, he knows this building better than we do." },
	{ title = "Newspaper cutting", text = "DETECTIVE REFUSES TO CLOSE PARK CASE. 'I know what they did,' he told reporters, and would not say how." },
	{ title = "Letter to the board", text = "He is not staff. He is the first trial. The mask is not a costume. It keeps his face where it is." },
	{ title = "Torn page", text = "If you wake up here, count the days. On the tenth they always move us. That is when the gate opens." },
}

Items.Radio = {
	"I've been watching this company for years. Stay quiet and stay together.",
	"Thirty missing people. Every one of them bought a ticket to Wonderlight Park.",
	"The park is owned by a shell company. Guess who pays its power bill.",
	"I found the van. There are scratches on the inside of the doors.",
	"The masked man has no birth record. As far as anyone knows, he was never born.",
	"A judge laughed at me today. Send me documents if you find any. I need proof.",
	"I know which vents lead out of the labs. Don't ask me how.",
	"The army has agreed to look at my file. Keep breathing down there.",
	"They have moved trucks to the border. Something is about to happen.",
	"Today. It has to be today. Get ready.",
}

Items.Endings = {
	EscapeFight = { "THE MASK COMES OFF", "You beat him and walked out through the gate he built to keep you in." },
	EscapeRun = { "OUT INTO THE COLD", "You ran while the gate was open. Somewhere behind you, he is still looking." },
	RescueFight = { "CURTAIN CALL", "When the soldiers broke in, there was nobody left for them to fight." },
	RescueHeld = { "DAY TEN", "You held on until help came through the wall. It was enough." },
}

Items.Achievements = {
	Reunited = "Leave your holding room",
	FirstBlood = "Defeat a creature",
	Doctor = "Bring back a fallen teammate",
	Honest = "Tell your team you were poisoned",
	Traitor = "Poison a meal and share it",
	Survivor = "Live to day five",
	Archivist = "Find every document",
	EscapeFight = "Ending: The Mask Comes Off",
	EscapeRun = "Ending: Out Into the Cold",
	RescueFight = "Ending: Curtain Call",
	RescueHeld = "Ending: Day Ten",
}

-- Flashlight colours. Earned by playing, or from an optional game pass.
Items.Lights = {
	{ id = "Standard", colour = Color3.fromRGB(255, 244, 220) },
	{ id = "Ice", colour = Color3.fromRGB(190, 224, 255), needs = "Survivor" },
	{ id = "Toxic", colour = Color3.fromRGB(190, 255, 170), needs = "Archivist" },
	{ id = "Circus", colour = Color3.fromRGB(255, 170, 170), needs = "RescueFight" },
	{ id = "Violet", colour = Color3.fromRGB(214, 180, 255), pass = "Violet" },
	{ id = "Gold", colour = Color3.fromRGB(255, 214, 120), pass = "Gold" },
}

return Items
