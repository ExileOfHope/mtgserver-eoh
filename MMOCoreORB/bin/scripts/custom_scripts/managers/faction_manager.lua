-- Custom faction registrations, loaded after scripts/managers/faction_manager.lua.
-- A name registered here replaces any base registration of the same name, so only
-- factions absent from the base file belong here.
--
-- { faction, playerAllowed, enemies, allies, adjustFactor }
--
-- Reference-derived entries follow datatables/faction/faction.tab from the newer
-- server (blank combatFactor = 1.0). Relationship lists are directional, as in the
-- reference; they are not made reciprocal.
--
-- Entries marked "no reference" are used by custom mobile templates but have no
-- faction.tab row. They are registered without relationships and with
-- playerAllowed = false so lookups succeed without inventing behavior.

factionList = {
	-- Reference-derived
	{ "afflicted", false, "survivor,survivor_guard", "", 1.0 },
	{ "azure_cabal", true, "", "", 1.0 },
	{ "droid_army", false, "mustafar_miners", "", 1.0 },
	{ "espa", false, "", "espa_guard", 1.0 },
	{ "espa_guard", false, "heroic_tusken", "espa", 1.0 },
	{ "faction_sayormi", false, "", "", 1.0 },
	{ "forest_kerritamba", true, "forest_outcast", "", 1.0 },
	{ "forest_outcast", true, "forest_kerritamba", "", 1.0 },
	-- Reference lists "espa,expa_guard"; expa_guard is not a defined faction and is omitted pending review.
	{ "heroic_tusken", false, "espa", "", 1.0 },
	{ "mustafar_miners", false, "droid_army", "", 1.0 },
	{ "neutral", false, "", "", 1.0 },
	{ "survivor", false, "", "", 1.0 },
	{ "survivor_guard", false, "afflicted", "", 1.0 },

	-- No reference
	{ "aclo", false, "", "", 1.0 },
	{ "chirq_council", false, "", "", 1.0 },
	{ "exar_kun", false, "", "", 1.0 },
	{ "heroic_sd", false, "", "", 1.0 },
	{ "lag", false, "", "", 1.0 },
	{ "tcg_familiar_imperial", false, "", "", 1.0 },
	{ "tcg_familiar_neutral", false, "", "", 1.0 },
	{ "tcg_familiar_rebel", false, "", "", 1.0 },
}
