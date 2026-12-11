-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarFinaleClickItemsTest.lua
local data, now = {}, 1000000

function readScreenPlayData(_, screenplay, key) return data[screenplay .. ":" .. key] end
function writeScreenPlayData(_, screenplay, key, value) data[screenplay .. ":" .. key] = value end
os.time = function() return now end

local function newItem(template)
	return { template = template }
end

local player = { played = {}, messages = {}, buffs = {} }

function SceneObject(object)
	return {
		getTemplateObjectPath = function() return object.template end,
		playEffect = function(_, effect, aux) object.played[#object.played + 1] = { effect, aux } end,
	}
end

function CreatureObject(object)
	return {
		sendSystemMessage = function(_, message) object.messages[#object.messages + 1] = message end,
		applyMustafarFinaleClickBuff = function(_, name) object.buffs[#object.buffs + 1] = name return true end,
	}
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarFinaleClickItems.lua")

-- The NGE item_stats.tab client_effect of each item. The shard's is a bare particle (.prt), as in NGE: the stock Pre-CU
-- client only accepts a client effect (FORM CLEF) on a played path and stops on it; the swg-ninja test client handles it.
local expectedEffects = {
	["object/tangible/loot/generic/usable/jedi_relic_01_generic.iff"] = "appearance/pt_special_hit_concuss.prt",
	["object/tangible/loot/mustafar/lava_crystal_click.iff"] = "clienteffect/mustafar/som_force_crystal_buff.cef",
	["object/tangible/loot/generic/usable/mustafar_foreman_sprint_stim.iff"] = false,
	["object/tangible/loot/generic/usable/mustafar_foreman_cooling_spray.iff"] = false,
}
for template, item in pairs(MustafarFinaleClickItems.items) do
	assert(expectedEffects[template] ~= nil, "unexpected click item " .. template)
	assert((item.effect or false) == expectedEffects[template], template .. " plays " .. tostring(item.effect))
end

local shard = newItem("object/tangible/loot/generic/usable/jedi_relic_01_generic.iff")
MustafarFinaleClickItems:use(shard, player)
assert(player.buffs[1] == "retaliation_shard")
assert(#player.played == 1 and player.played[1][1] == "appearance/pt_special_hit_concuss.prt" and player.played[1][2] == "")
assert(data["MustafarFinaleClickItems:long_reuse_4"] == tostring(now + 900))

-- The shared long_reuse_4 timer blocks the stim, and nothing is played or applied while it runs.
MustafarFinaleClickItems:use(newItem("object/tangible/loot/generic/usable/mustafar_foreman_sprint_stim.iff"), player)
assert(#player.buffs == 1 and #player.played == 1 and player.messages[1] == "You cannot use this again for 15 minutes and 0 seconds.")

-- The stim has no client effect.
now = now + 900
MustafarFinaleClickItems:use(newItem("object/tangible/loot/generic/usable/mustafar_foreman_sprint_stim.iff"), player)
assert(player.buffs[2] == "sprint_stim" and #player.played == 1)

print("Mustafar finale click item tests passed")
