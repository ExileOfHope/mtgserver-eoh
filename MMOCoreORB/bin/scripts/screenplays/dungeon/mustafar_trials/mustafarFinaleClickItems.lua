-- Mustafar click items (NGE item_stats.tab). The Shard of Retaliation (900s), Sprint Enhancement Stim and Cooling Spray
-- Unit (1800s) are in cool_down_group long_reuse_4 and share one per-player timer, set by whichever was used. The Lair
-- Crystal (900s) is in tow_finale. The timer is stored as an absolute os.time() so it survives relog and restart.
-- The buffs are the Pre-CU mappings (see CreatureObject Lua applyMustafarFinaleClickBuff).
MustafarFinaleClickItems = {
	items = {
		["object/tangible/loot/generic/usable/jedi_relic_01_generic.iff"] = {
			group = "long_reuse_4",
			buff = "retaliation_shard",
			cooldown = 900,
			effect = "appearance/pt_special_hit_concuss.prt",
		},
		["object/tangible/loot/mustafar/lava_crystal_click.iff"] = {
			group = "tow_finale",
			buff = "lair_crystal",
			cooldown = 900,
			effect = "clienteffect/mustafar/som_force_crystal_buff.cef",
		},
		["object/tangible/loot/generic/usable/mustafar_foreman_sprint_stim.iff"] = {
			group = "long_reuse_4",
			buff = "sprint_stim",
			cooldown = 1800,
		},
		["object/tangible/loot/generic/usable/mustafar_foreman_cooling_spray.iff"] = {
			group = "long_reuse_4",
			buff = "cooling_spray",
			cooldown = 1800,
		},
	},
}

function MustafarFinaleClickItems:getItem(pItem)
	return self.items[SceneObject(pItem):getTemplateObjectPath()]
end

function MustafarFinaleClickItems:getSecondsRemaining(pPlayer, item)
	local readyAt = tonumber(readScreenPlayData(pPlayer, "MustafarFinaleClickItems", item.group)) or 0
	return math.max(0, readyAt - os.time())
end

function MustafarFinaleClickItems:use(pItem, pPlayer)
	local item = self:getItem(pItem)
	if (item == nil) then
		return
	end

	local remaining = self:getSecondsRemaining(pPlayer, item)
	if (remaining > 0) then
		CreatureObject(pPlayer):sendSystemMessage(string.format("You cannot use this again for %d minutes and %d seconds.", math.floor(remaining / 60), remaining % 60))
		return
	end

	if (not CreatureObject(pPlayer):applyMustafarFinaleClickBuff(item.buff)) then
		return
	end

	writeScreenPlayData(pPlayer, "MustafarFinaleClickItems", item.group, tostring(os.time() + item.cooldown))

	-- The foreman consumables have no client effect in the source rows.
	if (item.effect ~= nil) then
		SceneObject(pPlayer):playEffect(item.effect, "")
	end
end

MustafarFinaleClickItemMenuComponent = {}

function MustafarFinaleClickItemMenuComponent:fillObjectMenuResponse(pItem, pMenuResponse, pPlayer)
	if (pItem == nil or pPlayer == nil) then
		return
	end

	if (SceneObject(pItem):isASubChildOf(pPlayer)) then
		LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(20, 3, "@ui_radial:item_use")
	end
end

function MustafarFinaleClickItemMenuComponent:handleObjectMenuSelect(pItem, pPlayer, selectedID)
	if (pItem == nil or pPlayer == nil or selectedID ~= 20) then
		return 0
	end

	if (not SceneObject(pItem):isASubChildOf(pPlayer) or CreatureObject(pPlayer):isDead() or CreatureObject(pPlayer):isIncapacitated()) then
		return 0
	end

	MustafarFinaleClickItems:use(pItem, pPlayer)
	return 0
end
