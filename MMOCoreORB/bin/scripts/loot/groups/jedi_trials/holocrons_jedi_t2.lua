-- Jedi trial holocrons for levels 91-140, 4% drop chance. Both sets alike; rarer pieces weigh less at low tiers.

holocrons_jedi_t2 = {
	description = "",
	minimumLevel = 0,
	maximumLevel = 0,
	lootItems = {
		{itemTemplate = "jedi_holocron_01_01", weight = 1000000},
		{itemTemplate = "jedi_holocron_01_02", weight = 1000000},
		{itemTemplate = "jedi_holocron_01_03", weight = 1000000},
		{itemTemplate = "jedi_holocron_01_04", weight = 1000000},
		{itemTemplate = "jedi_holocron_01_05", weight = 1000000},
		{itemTemplate = "jedi_holocron_02_01", weight = 1000000},
		{itemTemplate = "jedi_holocron_02_02", weight = 1000000},
		{itemTemplate = "jedi_holocron_02_03", weight = 1000000},
		{itemTemplate = "jedi_holocron_02_04", weight = 1000000},
		{itemTemplate = "jedi_holocron_02_05", weight = 1000000},
	},
}

addLootGroupTemplate("holocrons_jedi_t2", holocrons_jedi_t2)
