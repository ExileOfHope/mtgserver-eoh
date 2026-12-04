-- NGE item_stats.tab: both finale click items use a 900 s reuse time. The Shard of Retaliation is in cool_down_group
-- long_reuse_4 and the Lair Crystal in tow_finale; neither group is shared with any item on this server, so each
-- item keeps its own per-player timer. The timer is stored as an absolute os.time() so it survives relog and restart.
-- The buff is the Pre-CU mapping of the source towCrystalUberDs / crystal_buff_drained (see CreatureObject Lua applyMustafarFinaleClickBuff).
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
	SceneObject(pPlayer):playEffect(item.effect, "")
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
