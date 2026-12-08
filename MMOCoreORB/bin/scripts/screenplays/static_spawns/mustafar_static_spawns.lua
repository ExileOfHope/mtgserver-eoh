--This is to be used for static spawns that are NOT part of caves, cities, dungeons, poi's, or other large screenplays.
-- Mustafar ambient corpses (mustafar_corpse_data.lua): NGE npc.celebrity.corpse_spawner places a static,
-- invulnerable creature at each spawner and npc.static_npc.npc_dead lays it down in the npc_dead_01 mood.
MustafarStaticSpawnsScreenPlay = ScreenPlay:new {
	numberOfActs = 1,

	screenplayName = "MustafarStaticSpawnsScreenPlay",
	planet = "mustafar",
}

registerScreenPlay("MustafarStaticSpawnsScreenPlay", true)

function MustafarStaticSpawnsScreenPlay:start()
	if (isZoneEnabled(self.planet)) then
		self:spawnCorpses()
	end
end

function MustafarStaticSpawnsScreenPlay:spawnCorpses()
	for i = 1, #MustafarCorpseData.corpses, 1 do
		self:spawnCorpse(MustafarCorpseData.corpses[i])
	end
end

function MustafarStaticSpawnsScreenPlay:spawnCorpse(corpse)
	-- The source height is NGE terrain; settle on the floor at or below it (or the terrain where that is higher)
	local z = getWorldFloor(corpse.x, corpse.y, self.planet, corpse.z)
	local pMobile = spawnMobile(self.planet, corpse.mobile, 0, corpse.x, z, corpse.y, corpse.yaw, 0)

	if (pMobile == nil) then
		printLuaError("MustafarStaticSpawnsScreenPlay: unable to spawn " .. corpse.mobile .. " (source " .. corpse.objid .. ")")
		return
	end

	if (corpse.name ~= nil) then
		SceneObject(pMobile):setCustomObjectName(corpse.name)
	end

	CreatureObject(pMobile):setPvpStatusBitmask(0)
	AiAgent(pMobile):addObjectFlag(AI_STATIONARY)
	-- Template loading gives about 30% of factionless NPCs a random chat mood ID, which the client shows instead of the
	-- animation mood (the corpse stands). Clear it first.
	local rolledMood = CreatureObject(pMobile):getMoodString()

	if (rolledMood ~= nil and rolledMood ~= "" and rolledMood ~= "neutral") then
		Logger:log("MustafarStaticSpawnsScreenPlay: cleared rolled mood " .. rolledMood .. " on " .. corpse.mobile .. " (source " .. corpse.objid .. ")", LT_INFO)
	end

	CreatureObject(pMobile):setMood(0)
	CreatureObject(pMobile):setMoodString(MustafarCorpseData.mood)
end
