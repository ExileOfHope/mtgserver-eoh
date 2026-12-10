-- Jedi trial holocrons for the Dark Jedi Knight, 10% drop chance. Both sets alike; rarer pieces weigh less at low tiers.

holocrons_jedi_t3 = {
	description = "",
	minimumLevel = 0,
	maximumLevel = 0,
	lootItems = {
		{itemTemplate = "jedi_holocron_01_01", weight = 500000},
		{itemTemplate = "jedi_holocron_01_02", weight = 750000},
		{itemTemplate = "jedi_holocron_01_03", weight = 1000000},
		{itemTemplate = "jedi_holocron_01_04", weight = 1250000},
		{itemTemplate = "jedi_holocron_01_05", weight = 1500000},
		{itemTemplate = "jedi_holocron_02_01", weight = 500000},
		{itemTemplate = "jedi_holocron_02_02", weight = 750000},
		{itemTemplate = "jedi_holocron_02_03", weight = 1000000},
		{itemTemplate = "jedi_holocron_02_04", weight = 1250000},
		{itemTemplate = "jedi_holocron_02_05", weight = 1500000},
	},
}

addLootGroupTemplate("holocrons_jedi_t3", holocrons_jedi_t3)
