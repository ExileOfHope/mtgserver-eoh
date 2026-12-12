#include "templates/creature/PlayerCreatureTemplate.h"
#include "gtest/gtest.h"
#include <future>

#include "server/db/MySqlDatabase.h"
#include "server/db/ServerDatabase.h"
#include "server/zone/GroundZone.h"
#include "server/zone/ZoneProcessServer.h"
#include "server/zone/managers/object/ObjectManager.h"
#include "server/zone/managers/director/DirectorManager.h"
#include "server/zone/managers/skill/SkillManager.h"
#include "server/zone/managers/combat/CombatManager.h"
#include "server/zone/objects/creature/commands/DefaultAttackCommand.h"
#include "server/zone/objects/tangible/weapon/WeaponObject.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/creature/LuaCreatureObject.h"
#include "server/zone/objects/creature/ai/AiAgent.h"
#include "server/zone/objects/creature/ai/LuaAiAgent.h"
#include "server/zone/objects/creature/buffs/BuffCRC.h"
#include "server/zone/objects/creature/buffs/BuffDurationEvent.h"
#include "server/zone/objects/creature/buffs/PrivateSkillMultiplierBuff.h"
#include "server/zone/objects/creature/buffs/SingleUseBuff.h"
#include "server/zone/objects/creature/buffs/StateBuff.h"
#include "server/zone/objects/creature/commands/CreatureSnareAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureKnockdownAttackCommand.h"
#include "templates/creature/SharedCreatureObjectTemplate.h"
#include "templates/manager/DataArchiveStore.h"
#include "templates/manager/TemplateManager.h"
#include "server/zone/objects/player/components/EquipHamBonus.h"
#include "server/zone/objects/tangible/components/JediRobeAttributeListComponent.h"

namespace server {
namespace zone {
namespace objects {
namespace creature {
namespace test {

TEST(SynapticStimulationCollarTest, PreventsKnockdownWithoutClearingOtherControlsAndExpires) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<CreatureObject*> target = new CreatureObject();
	Locker locker(target);
	target->setPosture(CreaturePosture::UPRIGHT, false, false);
	target->setState(CreatureState::STUNNED | CreatureState::DIZZY | CreatureState::FROZEN | CreatureState::IMMOBILIZED, false);
	const uint64 controls = target->getStateBitmask();
	Reference<Buff*> buff = new Buff(target, STRING_HASHCODE("towMafosaMezImmune"), 20, BuffType::OTHER);
	{
		Locker buffLocker(buff);
		buff->setSkillModifier("private_knockdown_immunity", 1);
		target->addBuff(buff);
	}
	ASSERT_EQ(target->getSkillMod("private_knockdown_immunity"), 1);
	EXPECT_TRUE(target->hasEffectImmunity(CommandEffect::KNOCKDOWN));
	EXPECT_FALSE(target->hasEffectImmunity(CommandEffect::STUN));
	EXPECT_FALSE(target->hasEffectImmunity(CommandEffect::POSTUREDOWN));
	target->setPosture(CreaturePosture::KNOCKEDDOWN, false, false);
	EXPECT_FALSE(target->isKnockedDown());
	CreatureKnockdownAttackCommand command("creatureknockdownattack", nullptr);
	command.applyEffect(nullptr, target, CommandEffect::KNOCKDOWN, 0);
	EXPECT_FALSE(target->isKnockedDown());
	EXPECT_TRUE(target->checkKnockdownRecovery());
	EXPECT_EQ(target->getStateBitmask(), controls);
	target->setPosture(CreaturePosture::CROUCHED, false, false);
	EXPECT_EQ(target->getPosture(), CreaturePosture::CROUCHED);
	target->setPosture(CreaturePosture::INCAPACITATED, false, false);
	EXPECT_TRUE(target->isIncapacitated());
	target->setPosture(CreaturePosture::DEAD, false, false);
	EXPECT_TRUE(target->isDead());
	target->setPosture(CreaturePosture::UPRIGHT, false, false);

	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(target, buff);
	expiry->run();
	EXPECT_EQ(target->getSkillMod("private_knockdown_immunity"), 0);
	EXPECT_FALSE(target->hasEffectImmunity(CommandEffect::KNOCKDOWN));
	EXPECT_FALSE(target->hasBuff(STRING_HASHCODE("towMafosaMezImmune")));
	EXPECT_EQ(target->getStateBitmask(), controls);
	command.applyEffect(nullptr, target, CommandEffect::KNOCKDOWN, 0);
	EXPECT_TRUE(target->isKnockedDown());
	EXPECT_FALSE(target->checkKnockdownRecovery());
	target->clearKnockdownRecoveryEvent();
}

TEST(AiScriptDamageImmunityTest, BlocksDamageUntilDisabled) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);
	Reference<server::zone::objects::creature::ai::AiAgent*> target = new server::zone::objects::creature::ai::AiAgent();
	Reference<CreatureObject*> attacker = new CreatureObject();
	Locker locker(target);
	Locker attackerLocker(attacker, target);
	target->loadTemplateData(templateData);
	target->setPvpStatusBitmask(ObjectFlag::ATTACKABLE);
	target->setScriptDamageImmune(true);
	EXPECT_FALSE(target->isInNoCombatArea());
	EXPECT_TRUE(target->isAttackableBy(attacker.get()));

	target->inflictDamage(attacker, 0, 150, true, false, true);
	EXPECT_EQ(target->getHAM(0), 100);
	target->inflictDamage(attacker, 0, 150, true, String("combat"), false, true);
	EXPECT_EQ(target->getHAM(0), 100);

	target->setScriptDamageImmune(false);
	EXPECT_TRUE(target->isAttackableBy(attacker.get()));
	target->inflictDamage(attacker, 0, 10, true, false, true);
	EXPECT_EQ(target->getHAM(0), 90);
	target->inflictDamage(attacker, 0, 10, true, String("combat"), false, true);
	EXPECT_EQ(target->getHAM(0), 80);
	target->cancelRecoveryEvent();
}

TEST(AiIgnorePlayerTest, PlayersCannotAttackButOtherCreaturesCan) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);
	Reference<server::zone::objects::creature::ai::AiAgent*> target = new server::zone::objects::creature::ai::AiAgent();
	Reference<CreatureObject*> player = new CreatureObject();
	Reference<CreatureObject*> beetle = new CreatureObject();
	// isPlayerCreature() is decided by the template type.
	Reference<PlayerCreatureTemplate*> playerTemplate = new PlayerCreatureTemplate();
	playerTemplate->setBaseHAM(baseHAM);
	beetle->setGameObjectType(SceneObjectType::CREATURE);
	Locker locker(target);
	Locker playerLocker(player, target);
	Locker beetleLocker(beetle, target);
	target->loadTemplateData(templateData);
	player->loadTemplateData(playerTemplate);
	ASSERT_TRUE(player->isPlayerCreature());
	ASSERT_FALSE(beetle->isPlayerCreature());
	target->setPvpStatusBitmask(ObjectFlag::ATTACKABLE);

	EXPECT_FALSE(target->isIgnorePlayer());
	EXPECT_TRUE(target->isAttackableBy(player.get()));
	EXPECT_TRUE(target->isAttackableBy(beetle.get()));

	target->setIgnorePlayer(true);
	EXPECT_TRUE(target->isIgnorePlayer());
	EXPECT_FALSE(target->isAttackableBy(player.get()));
	EXPECT_TRUE(target->isAttackableBy(beetle.get()));

	target->setIgnorePlayer(false);
	EXPECT_TRUE(target->isAttackableBy(player.get()));
	target->cancelRecoveryEvent();
}

TEST(AiScriptDamageImmunityTest, LuaHealsPrimaryPoolsWithoutCallerLock) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);
	Reference<server::zone::objects::creature::ai::AiAgent*> target = new server::zone::objects::creature::ai::AiAgent();
	{
		Locker locker(target);
		target->loadTemplateData(templateData);
		for (int pool = 0; pool < 9; ++pool)
			target->setHAM(pool, 50, false);
	}

	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, target.get());
	server::zone::objects::creature::ai::LuaAiAgent agent(state);
	agent.healPrimaryHAMIfOutOfCombat(state);

	for (int pool = 0; pool < 9; ++pool)
		EXPECT_EQ(target->getHAM(pool), pool % 3 == 0 ? 100 : 50);
	{
		Locker locker(target);
		target->setHAM(0, 50, false);
		target->setState(CreatureState::COMBAT, false);
	}
	agent.healPrimaryHAMIfOutOfCombat(state);
	EXPECT_EQ(target->getHAM(0), 50);
}

TEST(AiScriptDamageImmunityTest, NonlethalDamageProtectsPrimaryPoolsUntilDisabled) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);
	Reference<server::zone::objects::creature::ai::AiAgent*> target = new server::zone::objects::creature::ai::AiAgent();
	Reference<CreatureObject*> attacker = new CreatureObject();
	Locker locker(target);
	Locker attackerLocker(attacker, target);
	target->loadTemplateData(templateData);
	target->setScriptNonlethalDamage(true);
	target->inflictDamage(attacker, 0, 150, true, false, false);
	target->inflictDamage(attacker, 3, 150, true, String("combat"), false, false);
	target->inflictDamage(attacker, 6, 150, true, false, false);
	EXPECT_EQ(target->getHAM(0), 1);
	EXPECT_EQ(target->getHAM(3), 1);
	EXPECT_EQ(target->getHAM(6), 1);
	target->setScriptNonlethalDamage(false);
	target->inflictDamage(attacker, 0, 1, true, false, false);
	EXPECT_EQ(target->getHAM(0), 0);
	target->cancelRecoveryEvent();
}

TEST(AiScriptDamageImmunityTest, LuaTimedSkillModBuffDoesNotStackAndExpires) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<server::zone::objects::creature::ai::AiAgent*> target = new server::zone::objects::creature::ai::AiAgent();
	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, target.get());
	server::zone::objects::creature::ai::LuaAiAgent agent(state);
	lua_pushstring(state, "mustafar_uplink_enrage");
	lua_pushstring(state, "combat_haste");
	lua_pushinteger(state, 50);
	lua_pushinteger(state, 18);
	agent.addTimedSkillModBuff(state);
	ASSERT_EQ(target->getSkillMod("combat_haste"), 50);
	Reference<Buff*> buff = target->getBuff(STRING_HASHCODE("mustafar_uplink_enrage"));
	ASSERT_NE(buff, nullptr);
	agent.addTimedSkillModBuff(state);
	EXPECT_EQ(target->getBuff(STRING_HASHCODE("mustafar_uplink_enrage")), buff.get());
	EXPECT_EQ(target->getSkillMod("combat_haste"), 50);
	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(target, buff);
	expiry->run();
	EXPECT_EQ(target->getSkillMod("combat_haste"), 0);
	EXPECT_FALSE(target->hasBuff(STRING_HASHCODE("mustafar_uplink_enrage")));
}

class ObiwanCombatManagerTestAccess : public CombatManager {
public:
	using CombatManager::applyDamageModifiers;
};

TEST(ObiwanCrystalBuffTest, HealthOnlyBonusAndNativeExpiryBeforeSecondRound) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);

	Reference<CreatureObject*> target = new CreatureObject();
	{
		Locker locker(target);
		target->loadTemplateData(templateData);
		target->addSkillMod(SkillModManager::BUFF, "private_damage_divisor", 20, false);
	}

	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, target.get());
	LuaCreatureObject player(state);
	player.applyObiwanCrystalBuff(state);

	Reference<Buff*> buff = target->getBuff(STRING_HASHCODE("mustafar_obiwan_crystal_buff"));
	ASSERT_NE(buff, nullptr);
	EXPECT_EQ(buff->getBuffDuration(), 500);
	for (int pool : {CreatureAttribute::HEALTH, CreatureAttribute::ACTION, CreatureAttribute::MIND}) {
		EXPECT_EQ(target->getMaxHAM(pool), 3100);
		EXPECT_EQ(target->getHAM(pool), 3100);
	}
	for (int pool : {1, 2, 4, 5, 7, 8}) {
		EXPECT_EQ(target->getMaxHAM(pool), 100);
		EXPECT_EQ(target->getHAM(pool), 100);
	}
	EXPECT_GT(buff->getTimeLeft(), 499);
	EXPECT_LE(buff->getTimeLeft(), 500);
	EXPECT_EQ(target->getSkillMod("private_damage_multiplier"), 0);
	EXPECT_EQ(target->getSkillMod("private_damage_divisor"), 20);

	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(target, buff);
	expiry->run();
	for (int pool : {CreatureAttribute::HEALTH, CreatureAttribute::ACTION, CreatureAttribute::MIND}) {
		EXPECT_EQ(target->getMaxHAM(pool), 100);
		EXPECT_EQ(target->getHAM(pool), 100);
	}
	EXPECT_EQ(target->getSkillMod("private_damage_multiplier"), 0);
	EXPECT_EQ(target->getSkillMod("private_damage_divisor"), 20);
	EXPECT_FALSE(target->hasBuff(STRING_HASHCODE("mustafar_obiwan_crystal_buff")));

	Luna<LuaCreatureObject>::Register(state);
	lua_pushlightuserdata(state, target.get());
	lua_setglobal(state, "owner");
	ASSERT_TRUE(lua.runString(R"(
		ScreenPlay = {}
		function ScreenPlay:new(value) return value end
		function registerScreenPlay() end
		MustafarInstances = {resetHandlers = {}}
		dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarObiwanCave.lua")
		local phase = 6
		local boss = {}
		function boss:setPvpStatusBitmask() end
		function boss:setScriptNonlethalDamage() end
		function boss:setScriptDamageImmune() end
		function boss:addDefender() end
		function boss:equipPrimaryWeapon() end
		function boss:setFollowObject() end
		function CreatureObject(p) return p == owner and LuaCreatureObject(p) or p end
		function AiAgent(p) return p end
		function getSceneObject() return boss end
		function MustafarObiwanCave:ownerInside() return owner end
		function readData(key)
			if key == MustafarObiwanCave:key("epoch") then return 1 end
			if key == MustafarObiwanCave:key("phase") then return phase end
			return 0
		end
		function writeData(name, value) if name == MustafarObiwanCave:key("phase") then phase = value end end
		function getRandomNumber(minimum) return minimum end
		function createEvent() end
		MustafarObiwanCave:startFight({}, "1|2")
		assert(phase == 7)
	)"));
	EXPECT_FALSE(target->hasBuff(STRING_HASHCODE("mustafar_obiwan_crystal_buff")));
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 100);
}

TEST(ObiwanCrystalBuffTest, DamageFactorSurvivesForceRunAndFeignActivationExpiryAndRemovalOrder) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);

	Reference<CreatureObject*> target = new CreatureObject();
	const uint32 unrelatedCRC = STRING_HASHCODE("obiwan_crystal_test_unrelated");
	{
		Locker locker(target);
		target->loadTemplateData(templateData);
		Reference<Buff*> unrelatedBuff = new Buff(target, unrelatedCRC, 500, BuffType::OTHER);
		Locker buffLocker(unrelatedBuff);
		unrelatedBuff->setSkillModifier("private_attack_accuracy", 25);
		target->addBuff(unrelatedBuff);
	}

	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, target.get());
	LuaCreatureObject player(state);
	Reference<WeaponObject*> weapon = new WeaponObject();
	Reference<SharedWeaponObjectTemplate*> weaponTemplate = new SharedWeaponObjectTemplate();
	weaponTemplate->setAttackType(SharedWeaponObjectTemplate::MELEEATTACK);
	{
		Locker weaponLocker(weapon);
		weapon->loadTemplateData(weaponTemplate);
	}
	DefaultAttackCommand command("defaultattack", nullptr);
	CreatureAttackData attack("", &command, 0);
	ObiwanCombatManagerTestAccess combat;
	auto damage = [&](float baseDamage = 800) {
		Locker locker(target);
		return combat.applyDamageModifiers(target, weapon, baseDamage, attack);
	};
	auto addModifiers = [&](const char* name, int multiplier, int divisor) {
		Reference<Buff*> buff;
		Locker locker(target);
		if (multiplier == 0) {
			buff = new PrivateSkillMultiplierBuff(target, String(name).hashCode(), 60, BuffType::JEDI);
		} else {
			Reference<SingleUseBuff*> feign = new SingleUseBuff(target, String(name).hashCode(), 60, BuffType::OTHER, STRING_HASHCODE("feigndeath"));
			Locker feignLocker(feign);
			Vector<uint32> observerTypes;
			observerTypes.add(ObserverEventType::COMBATCOMMANDENQUEUED);
			feign->init(&observerTypes);
			buff = feign;
		}
		Locker buffLocker(buff);
		buff->setSkillModifier("private_damage_multiplier", multiplier);
		buff->setSkillModifier("private_damage_divisor", divisor);
		target->addBuff(buff);
		return buff;
	};
	auto expire = [&](Buff* buff) {
		Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(target, buff);
		expiry->run();
	};

	// Mirrors the crystal multiplier in CombatManager::applyDamageModifiers.
	const float crystal = 2.0f;

	// Both application orders and both cleanup orders use the native buff path.
	for (bool crystalFirst : {false, true}) {
		for (bool crystalExpiresFirst : {false, true}) {
			SCOPED_TRACE(crystalFirst);
			SCOPED_TRACE(crystalExpiresFirst);
			EXPECT_FLOAT_EQ(damage(), 800);
			if (crystalFirst)
				player.applyObiwanCrystalBuff(state);
			auto run = addModifiers("private_force_run_multiplier", 0, 20);
			addModifiers("private_feign_damage_buff", 5, 4);
			EXPECT_FLOAT_EQ(damage(), crystalFirst ? 800.0f * 5 / 24 * crystal : 800.0f * 5 / 24);
			if (!crystalFirst)
				player.applyObiwanCrystalBuff(state);
			EXPECT_FLOAT_EQ(damage(), 800.0f * 5 / 24 * crystal);
			player.applyObiwanCrystalBuff(state);
			EXPECT_FLOAT_EQ(damage(), 800.0f * 5 / 24 * crystal);
			if (crystalExpiresFirst) {
				expire(target->getBuff(STRING_HASHCODE("mustafar_obiwan_crystal_buff")));
				EXPECT_FLOAT_EQ(damage(), 800.0f * 5 / 24);
			}
			expire(run);
			EXPECT_FLOAT_EQ(damage(), crystalExpiresFirst ? 1000 : 1000 * crystal);
			{
				Locker locker(target);
				target->removeFeignedDeath();
			}
			EXPECT_FALSE(target->hasBuff(STRING_HASHCODE("private_feign_damage_buff")));
			EXPECT_FLOAT_EQ(damage(), crystalExpiresFirst ? 800 : 800 * crystal);
			player.removeObiwanCrystalBuff(state);
			EXPECT_FLOAT_EQ(damage(), 800);
			EXPECT_EQ(target->getSkillMod("private_damage_multiplier"), 0);
			EXPECT_EQ(target->getSkillMod("private_damage_divisor"), 0);
		}
	}
	player.applyObiwanCrystalBuff(state);
	auto run = addModifiers("private_force_run_multiplier", 0, 20);
	EXPECT_FLOAT_EQ(damage(), 40 * crystal);
	player.removeObiwanCrystalBuff(state);
	EXPECT_FLOAT_EQ(damage(), 40);
	expire(run);
	EXPECT_FLOAT_EQ(damage(), 800);
	player.applyObiwanCrystalBuff(state);
	EXPECT_FLOAT_EQ(damage(444), 444 * crystal);
	EXPECT_FLOAT_EQ(damage(445), 445 * crystal);
	run = addModifiers("private_force_run_multiplier", 0, 20);
	addModifiers("private_feign_damage_buff", 5, 4);
	{
		Locker locker(target);
		target->removeFeignedDeath();
	}
	EXPECT_FLOAT_EQ(damage(), 40 * crystal);
	expire(run);
	EXPECT_FLOAT_EQ(damage(), 800 * crystal);
	command.setForceAttack(true);
	CreatureAttackData forceAttack("", &command, 0);
	{
		Locker locker(target);
		EXPECT_FLOAT_EQ(combat.applyDamageModifiers(target, weapon, 800, forceAttack), 800 * crystal);
	}
	player.removeObiwanCrystalBuff(state);
	{
		Locker locker(target);
		EXPECT_FLOAT_EQ(combat.applyDamageModifiers(target, weapon, 800, forceAttack), 800);
	}
	EXPECT_TRUE(target->hasBuff(unrelatedCRC));
	EXPECT_EQ(target->getSkillMod("private_attack_accuracy"), 25);
}

// A pet's speeds are saved with it, and loading puts them over the ones from its template.
TEST(PetSpeedTest, LoadingASavedPetTakesTheSpeedsFromItsTemplate) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());
	auto templateManager = TemplateManager::instance();

	if (templateManager->loadedTemplatesCount == 0)
		templateManager->loadLuaTemplates();

	// A listed mount, a mount missing from pet_manager.lua, a droid and two faction pets
	for (const char* name : {"object/mobile/bantha.iff", "object/mobile/blurrg.iff", "object/mobile/r2_crafted.iff",
			"object/mobile/atst.iff", "object/mobile/dressed_stormtrooper_m.iff"}) {
		SCOPED_TRACE(name);
		const uint32 crc = String(name).hashCode();
		auto petTemplate = dynamic_cast<SharedCreatureObjectTemplate*>(templateManager->getTemplate(crc));
		ASSERT_NE(petTemplate, nullptr);
		ASSERT_GT(petTemplate->getSpeed().size(), 1);
		const float run = petTemplate->getSpeed().get(0), walk = petTemplate->getSpeed().get(1);

		Reference<AiAgent*> pet = new AiAgent();
		Locker locker(pet);
		pet->setServerObjectCRC(crc);
		pet->initializeContainerObjectsMap();
		pet->loadTemplateData(petTemplate);

		// As read from the database: the speeds its template had then, half grown, trained as a mount, slowed by a buff
		pet->setRunSpeed(run - 1.f, false);
		pet->setWalkSpeed(walk + 1.f, false);
		pet->setHeight(0.7f, false);
		pet->setOptionBit(0x1000, false);
		pet->setSpeedMultiplierMod(0.5f, false);

		pet->notifyLoadFromDatabase();

		EXPECT_FLOAT_EQ(pet->getRunSpeed(), run);
		EXPECT_FLOAT_EQ(pet->getWalkSpeed(), walk);
		EXPECT_FLOAT_EQ(pet->getHeight(), 0.7f);
		EXPECT_TRUE(pet->getOptionsBitmask() & 0x1000);
		EXPECT_FLOAT_EQ(pet->getSpeedMultiplierMod(), 0.5f);
	}
}

TEST(MustafarDecrepitDebuffTest, MapsNgeDebuffsToPreCuStats) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(1000);
	templateData->setBaseHAM(baseHAM);

	Reference<CreatureObject*> target = new CreatureObject();
	{
		Locker locker(target);
		target->loadTemplateData(templateData);
		target->addSkillMod(SkillModManager::PERMANENTMOD, "dodge", 40, false);
		target->addSkillMod(SkillModManager::PERMANENTMOD, "block", 20, false);
	}

	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, target.get());
	LuaCreatureObject player(state);

	lua_pushstring(state, "unknown");
	player.applyMustafarDecrepitDebuff(state);
	EXPECT_FALSE(lua_toboolean(state, -1));

	// Trap: half of each primary pool for 180 s; reapplying replaces it instead of halving again.
	lua_pushstring(state, "biological_suppression");
	player.applyMustafarDecrepitDebuff(state);
	EXPECT_TRUE(lua_toboolean(state, -1));
	Reference<Buff*> suppression = target->getBuff(STRING_HASHCODE("mustafar_decrepit_biological_suppression"));
	ASSERT_NE(suppression, nullptr);
	EXPECT_EQ(suppression->getBuffDuration(), 180);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 500);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::ACTION), 500);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::MIND), 500);
	lua_pushstring(state, "biological_suppression");
	player.applyMustafarDecrepitDebuff(state);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 500);

	// Guardian: -100 melee and ranged defense for 60 s.
	lua_pushstring(state, "hunted");
	player.applyMustafarDecrepitDebuff(state);
	Reference<Buff*> hunted = target->getBuff(STRING_HASHCODE("mustafar_decrepit_hunted"));
	ASSERT_NE(hunted, nullptr);
	EXPECT_EQ(hunted->getBuffDuration(), 60);
	EXPECT_EQ(target->getSkillMod("melee_defense"), -100);
	EXPECT_EQ(target->getSkillMod("ranged_defense"), -100);

	// Guardian pulse: secondary defenses lose 35% of their current value; reapplying does not compound.
	lua_pushstring(state, "guardian_taint");
	player.applyMustafarDecrepitDebuff(state);
	EXPECT_EQ(target->getSkillMod("dodge"), 26);
	EXPECT_EQ(target->getSkillMod("block"), 13);
	EXPECT_EQ(target->getSkillMod("counterattack"), 0);
	lua_pushstring(state, "guardian_taint");
	player.applyMustafarDecrepitDebuff(state);
	EXPECT_EQ(target->getSkillMod("dodge"), 26);
	EXPECT_EQ(target->getBuff(STRING_HASHCODE("mustafar_decrepit_guardian_taint"))->getBuffDuration(), 60);

	{
		Locker locker(target);
		target->removeBuff(STRING_HASHCODE("mustafar_decrepit_guardian_taint"));
		target->removeBuff(STRING_HASHCODE("mustafar_decrepit_hunted"));
		target->removeBuff(STRING_HASHCODE("mustafar_decrepit_biological_suppression"));
	}
	EXPECT_EQ(target->getSkillMod("dodge"), 40);
	EXPECT_EQ(target->getSkillMod("melee_defense"), 0);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 1000);
}

TEST(MustafarFinaleClickBuffTest, MapsNgeBuffsToHamAndSecondaryDefenseAndExpires) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);

	Reference<CreatureObject*> target = new CreatureObject();
	{
		Locker locker(target);
		target->loadTemplateData(templateData);
	}

	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, target.get());
	LuaCreatureObject player(state);

	lua_pushstring(state, "unknown");
	player.applyMustafarFinaleClickBuff(state);
	EXPECT_FALSE(lua_toboolean(state, -1));
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 0);

	lua_pushstring(state, "lair_crystal");
	player.applyMustafarFinaleClickBuff(state);
	Reference<Buff*> lair = target->getBuff(STRING_HASHCODE("mustafar_finale_lair_crystal_buff"));
	ASSERT_NE(lair, nullptr);
	EXPECT_EQ(lair->getBuffDuration(), 120);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 700);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::ACTION), 250);
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 6);

	lua_pushstring(state, "retaliation_shard");
	player.applyMustafarFinaleClickBuff(state);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 2300);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::ACTION), 650);
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 25);

	EXPECT_EQ(target->getSkillMod("saber_block"), 0);

	Reference<PlayerObject*> ghost = new PlayerObject();
	{
		Locker locker(target);
		ghost->initializeContainerObjectsMap();
		target->setContainerComponent("ContainerComponent");
		target->initializeContainerObjectsMap();
		target->getSlottedObjects()->put("ghost", ghost.get());
		ghost->setJediState(4, false);
	}
	lua_pushstring(state, "lair_crystal");
	player.applyMustafarFinaleClickBuff(state);
	EXPECT_EQ(target->getSkillMod("saber_block"), 1);
	lua_pushstring(state, "retaliation_shard");
	player.applyMustafarFinaleClickBuff(state);
	EXPECT_EQ(target->getSkillMod("saber_block"), 4);
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 25);

	lair = target->getBuff(STRING_HASHCODE("mustafar_finale_lair_crystal_buff"));
	ASSERT_NE(lair, nullptr);
	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(target, lair);
	expiry->run();
	Reference<Buff*> shard = target->getBuff(STRING_HASHCODE("mustafar_finale_retaliation_shard_buff"));
	ASSERT_NE(shard, nullptr);
	EXPECT_EQ(shard->getBuffDuration(), 180);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 1700);
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 19);
	EXPECT_EQ(target->getSkillMod("saber_block"), 3);
}

namespace {
Reference<CreatureObject*> createConsumableTestCreature() {
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);

	Reference<CreatureObject*> creature = new CreatureObject();
	Locker locker(creature);
	creature->loadTemplateData(templateData);
	return creature;
}

bool applyClickBuff(CreatureObject* creature, const char* name) {
	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushlightuserdata(state, creature);
	LuaCreatureObject player(state);
	lua_pushstring(state, name);
	player.applyMustafarFinaleClickBuff(state);
	return lua_toboolean(state, -1);
}

void expireBuff(CreatureObject* creature, uint32 crc) {
	Reference<Buff*> buff = creature->getBuff(crc);
	ASSERT_NE(buff, nullptr);
	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(creature, buff);
	expiry->run();
}
}

TEST(MustafarForemanConsumableBuffTest, CoolingSpray) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<CreatureObject*> target = createConsumableTestCreature();
	const uint32 crc = STRING_HASHCODE("mustafar_foreman_cooling_spray_buff");

	{
		Locker locker(target);
		target->addSkillMod(SkillModManager::TEMPORARYMOD, "absorption_fire", 20, false);
	}

	EXPECT_TRUE(applyClickBuff(target, "cooling_spray"));
	Reference<Buff*> spray = target->getBuff(crc);
	ASSERT_NE(spray, nullptr);
	EXPECT_EQ(spray->getBuffDuration(), 120);
	EXPECT_EQ(target->getSkillMod("absorption_fire"), 70);
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 4);
	EXPECT_EQ(target->getSkillMod("saber_block"), 0);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 100);
	EXPECT_EQ(target->getMaxHAM(CreatureAttribute::ACTION), 100);

	expireBuff(target, crc);
	EXPECT_EQ(target->getSkillMod("absorption_fire"), 20);
	EXPECT_EQ(target->getSkillMod("private_center_of_being"), 0);

	Reference<PlayerObject*> ghost = new PlayerObject();
	{
		Locker locker(target);
		ghost->initializeContainerObjectsMap();
		target->setContainerComponent("ContainerComponent");
		target->initializeContainerObjectsMap();
		target->getSlottedObjects()->put("ghost", ghost.get());
		ghost->setJediState(4, false);
	}

	EXPECT_TRUE(applyClickBuff(target, "cooling_spray"));
	EXPECT_EQ(target->getSkillMod("saber_block"), 1);
	expireBuff(target, crc);
	EXPECT_EQ(target->getSkillMod("saber_block"), 0);
	EXPECT_EQ(target->getSkillMod("absorption_fire"), 20);
}

TEST(MustafarForemanConsumableBuffTest, SprintStim) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<CreatureObject*> target = createConsumableTestCreature();
	const uint32 crc = STRING_HASHCODE("burstrun");

	{
		Locker locker(target);
		target->updateCooldownTimer("burstrun", 100000);
	}

	EXPECT_TRUE(applyClickBuff(target, "sprint_stim"));
	Reference<Buff*> run = target->getBuff(crc);
	ASSERT_NE(run, nullptr);
	EXPECT_EQ(run->getBuffDuration(), 60);
	EXPECT_NEAR(target->getSpeedMultiplierMod(), 1.75f, 0.0025f);
	EXPECT_NEAR(target->getAccelerationMultiplierMod(), 1.75f, 0.0025f);
	EXPECT_FALSE(target->checkCooldownRecovery("burstrun"));
	EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), 100);
	EXPECT_EQ(target->getHAM(CreatureAttribute::ACTION), 100);
	EXPECT_EQ(target->getHAM(CreatureAttribute::MIND), 100);
	EXPECT_FALSE(applyClickBuff(target, "sprint_stim"));
	expireBuff(target, crc);
	EXPECT_FLOAT_EQ(target->getSpeedMultiplierMod(), 1.f);

	Reference<CreatureObject*> rested = createConsumableTestCreature();
	EXPECT_TRUE(applyClickBuff(rested, "sprint_stim"));
	EXPECT_TRUE(rested->checkCooldownRecovery("burstrun"));

	const uint32 blockers[] = {STRING_HASHCODE("gallop"), STRING_HASHCODE("retreat"),
		BuffCRC::JEDI_FORCE_RUN_1, BuffCRC::JEDI_FORCE_RUN_2, BuffCRC::JEDI_FORCE_RUN_3};

	for (uint32 blocker : blockers) {
		SCOPED_TRACE(blocker);
		Reference<CreatureObject*> blocked = createConsumableTestCreature();
		Reference<Buff*> buff = new Buff(blocked, blocker, 30, BuffType::SKILL);
		{
			Locker locker(blocked);
			Locker buffLocker(buff);
			blocked->addBuff(buff);
		}
		EXPECT_FALSE(applyClickBuff(blocked, "sprint_stim"));
		EXPECT_FALSE(blocked->hasBuff(crc));
	}

	Reference<CreatureObject*> mounted = createConsumableTestCreature();
	{
		Locker locker(mounted);
		mounted->setState(CreatureState::RIDINGMOUNT, false);
	}
	ASSERT_TRUE(mounted->isRidingMount());
	EXPECT_FALSE(applyClickBuff(mounted, "sprint_stim"));
	EXPECT_FALSE(mounted->hasBuff(crc));
}

namespace {
Reference<CreatureObject*> createHamBonusCreature() {
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);

	Reference<CreatureObject*> creature = new CreatureObject();
	Locker locker(creature);
	creature->loadTemplateData(templateData);
	return creature;
}

Reference<TangibleObject*> createHamBonusItem(SharedTangibleObjectTemplate* templateData, uint64 objectID) {
	Reference<TangibleObject*> item = new TangibleObject();
	Locker locker(item);
	item->loadTemplateData(templateData);
	item->_setObjectID(objectID);
	return item;
}

Reference<SharedTangibleObjectTemplate*> createHamBonusTemplate(int health, int action) {
	Reference<SharedTangibleObjectTemplate*> templateData = new SharedTangibleObjectTemplate();
	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	LuaObject value(state);
	lua_pushinteger(state, health);
	templateData->parseVariableData("equipHealthBonus", &value);
	lua_pushinteger(state, action);
	templateData->parseVariableData("equipActionBonus", &value);
	return templateData;
}
}

TEST(EquipHamBonusTest, AppliesWithoutHealingClampsAndCountsOnce) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<CreatureObject*> target = createHamBonusCreature();
	auto bonusTemplate = createHamBonusTemplate(400, 100);
	Reference<TangibleObject*> item = createHamBonusItem(bonusTemplate, 101);

	{
		Locker locker(target);
		target->setHAM(CreatureAttribute::HEALTH, 60, false);

		EquipHamBonus::apply(target, item);
		EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 500);
		EXPECT_EQ(target->getMaxHAM(CreatureAttribute::ACTION), 200);
		EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), 60);
		EXPECT_EQ(target->getHAM(CreatureAttribute::ACTION), 100);

		EquipHamBonus::remove(target, item);
		EXPECT_EQ(target->getMaxHAM(CreatureAttribute::HEALTH), 100);
		EXPECT_EQ(target->getMaxHAM(CreatureAttribute::ACTION), 100);
		EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), 60);

		EquipHamBonus::apply(target, item);
		target->setHAM(CreatureAttribute::HEALTH, 500, false);
		EquipHamBonus::remove(target, item);
		EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), 100);

		EquipHamBonus::apply(target, item);
		target->setHAM(CreatureAttribute::HEALTH, 500, false);
		target->setWounds(CreatureAttribute::HEALTH, 300, false);
		EquipHamBonus::remove(target, item);
		EXPECT_LT(target->getWounds(CreatureAttribute::HEALTH), target->getMaxHAM(CreatureAttribute::HEALTH));
		EXPECT_GE(target->getHAM(CreatureAttribute::HEALTH), 1);
		EXPECT_LE(target->getHAM(CreatureAttribute::HEALTH), target->getMaxHAM(CreatureAttribute::HEALTH));

		// Removal respects the wound cap, not just the new maximum
		target->setWounds(CreatureAttribute::HEALTH, 0, false);
		target->setHAM(CreatureAttribute::HEALTH, 100, false);
		EquipHamBonus::apply(target, item);
		target->setWounds(CreatureAttribute::HEALTH, 30, false);
		target->setHAM(CreatureAttribute::HEALTH, 470, false);
		EquipHamBonus::remove(target, item);
		EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), 70);

		// A debuff larger than the base maximum must not leave a living wearer at zero or below
		target->setWounds(CreatureAttribute::HEALTH, 0, false);
		EquipHamBonus::apply(target, item);
		target->addMaxHAM(CreatureAttribute::HEALTH, -450, false);
		target->setHAM(CreatureAttribute::HEALTH, 50, false);
		EquipHamBonus::remove(target, item);
		EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), 1);
		target->addMaxHAM(CreatureAttribute::HEALTH, 450, false);

		// An already incapacitated pool is not raised
		EquipHamBonus::apply(target, item);
		target->setHAM(CreatureAttribute::HEALTH, -20, false);
		EquipHamBonus::remove(target, item);
		EXPECT_EQ(target->getHAM(CreatureAttribute::HEALTH), -20);
		target->setHAM(CreatureAttribute::HEALTH, 100, false);

		target->setContainerComponent("ContainerComponent");
		target->initializeContainerObjectsMap();
		target->getSlottedObjects()->put("chest2", item.get());
		target->getSlottedObjects()->put("bicep_l", item.get());
		EXPECT_EQ(EquipHamBonus::getEquipped(target, CreatureAttribute::HEALTH), 400);
		EXPECT_EQ(EquipHamBonus::getEquipped(target, CreatureAttribute::ACTION), 100);
		EXPECT_EQ(EquipHamBonus::getEquipped(target, CreatureAttribute::MIND), 0);
	}

	Reference<TangibleObject*> inventory = createHamBonusItem(new SharedTangibleObjectTemplate(), 102);
	Reference<TangibleObject*> carried = createHamBonusItem(bonusTemplate, 103);
	{
		Locker locker(target);
		inventory->setContainerComponent("ContainerComponent");
		inventory->initializeContainerObjectsMap();
		inventory->getContainerObjects()->put(carried->getObjectID(), carried.get());
		target->getSlottedObjects()->put("inventory", inventory.get());
		EXPECT_EQ(EquipHamBonus::getEquipped(target, CreatureAttribute::HEALTH), 400);

		Reference<CreatureObject*> plain = createHamBonusCreature();
		Locker plainLocker(plain, target);
		EquipHamBonus::apply(plain, inventory);
		EXPECT_EQ(plain->getMaxHAM(CreatureAttribute::HEALTH), 100);
		EXPECT_EQ(plain->getMaxHAM(CreatureAttribute::ACTION), 100);
	}
}

TEST(JediRobeAttributeTest, ListsEveryPublicModifier) {
	VectorMap<String, int> templateMods, wearableMods, none;
	templateMods.put("jedi_force_power_max", 250);
	templateMods.put("jedi_force_power_regen", 10);
	templateMods.put("saber_block", 1);
	templateMods.put("private_jedi_difficulty", 5);
	wearableMods.put("saber_block", 3);
	wearableMods.put("force_damage", 20);
	wearableMods.put("force_accuracy", 15);
	wearableMods.put("onehandlightsaber_accuracy", 2);
	wearableMods.put("jedi_force_power_max", 50);
	wearableMods.put("melee_defense", -5);

	auto shown = JediRobeAttributeListComponent::getModAttributes(&templateMods, &wearableMods);
	EXPECT_EQ(shown.size(), 6);
	EXPECT_EQ(shown.get("jedi_robe_power"), 300);
	EXPECT_EQ(shown.get("jedi_robe_regen"), 10);
	EXPECT_EQ(shown.get("cat_skill_mod_bonus.@stat_n:saber_block"), 4);
	EXPECT_EQ(shown.get("cat_skill_mod_bonus.@stat_n:force_damage"), 20);
	EXPECT_EQ(shown.get("cat_skill_mod_bonus.@stat_n:force_accuracy"), 15);
	EXPECT_EQ(shown.get("cat_skill_mod_bonus.@stat_n:onehandlightsaber_accuracy"), 2);

	EXPECT_EQ(JediRobeAttributeListComponent::getModAttributes(&none, &none).size(), 0);
}

TEST(ScreenPlaySnapshotTest, WaitsForDeathObserver) {
	using server::zone::managers::director::DirectorManager;
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	Reference<CreatureObject*> first = new CreatureObject();
	Reference<CreatureObject*> second = new CreatureObject();
	class SnapshotThread : public Thread {
	public:
		SceneObject* first;
		SceneObject* second;
		std::promise<void> started;
		std::promise<std::string> result;

		SnapshotThread(SceneObject* firstObject, SceneObject* secondObject)
			: first(firstObject), second(secondObject) {}

		void run() override {
			Lua lua;
			lua.init();
			lua_State* state = lua.getLuaState();
			lua_pushlightuserdata(state, first);
			lua_pushlightuserdata(state, second);
			lua_pushstring(state, "twinSnapshot:first");
			lua_pushstring(state, "twinSnapshot:second");
			started.set_value();
			int count = DirectorManager::readStringPairWithObjectLocks(state);
			result.set_value(count == 3 ? std::string(lua_tostring(state, -2)) : std::string());
		}
	};
	DirectorManager::instance();
	SnapshotThread worker(first, second);
	auto ready = worker.started.get_future();
	auto snapshot = worker.result.get_future();
	Locker secondLock(second);
	worker.start();
	ready.wait();
	EXPECT_EQ(snapshot.wait_for(std::chrono::milliseconds(50)), std::future_status::timeout);
	Lua lua;
	lua.init();
	lua_State* state = lua.getLuaState();
	lua_pushstring(state, "twinSnapshot:second");
	lua_pushstring(state, "recorded");
	DirectorManager::writeStringSharedMemory(state);
	secondLock.release();
	EXPECT_EQ(snapshot.get(), "recorded");
	worker.join();
}

TEST(CreatureSnareAttackTest, CombinedStateClearRemovesBuffAndStartsRecovery) {
	Reference<CreatureObject*> target = new CreatureObject();
	Locker locker(target);
	CreatureSnareAttackCommand command("creaturesnareattack", nullptr);
	uint32 snareCRC = Long::hashCode(CreatureState::IMMOBILIZED);

	command.onSuccessfulHit(nullptr, target);
	ASSERT_TRUE(target->isSnared());
	Reference<Buff*> originalBuff = target->getBuff(snareCRC);
	ASSERT_NE(originalBuff, nullptr);

	command.onSuccessfulHit(nullptr, target);
	EXPECT_EQ(target->getBuff(snareCRC), originalBuff.get());

	target->setState(CreatureState::STUNNED, false);
	target->clearState(CreatureState::IMMOBILIZED | CreatureState::STUNNED, false);
	EXPECT_FALSE(target->isSnared());
	EXPECT_FALSE(target->isStunned());
	EXPECT_FALSE(target->hasBuff(snareCRC));
	EXPECT_FALSE(target->checkCooldownRecovery("creatureSnareAttackRecovery"));

	command.onSuccessfulHit(nullptr, target);
	EXPECT_FALSE(target->isSnared());
}

TEST(CreatureSnareAttackTest, BuffRemovalStartsRecovery) {
	Reference<CreatureObject*> target = new CreatureObject();
	Locker locker(target);
	CreatureSnareAttackCommand command("creaturesnareattack", nullptr);
	uint32 snareCRC = Long::hashCode(CreatureState::IMMOBILIZED);

	command.onSuccessfulHit(nullptr, target);
	ASSERT_TRUE(target->isSnared());
	ASSERT_TRUE(target->removeBuff(snareCRC));
	EXPECT_FALSE(target->isSnared());
	EXPECT_FALSE(target->checkCooldownRecovery("creatureSnareAttackRecovery"));
}

TEST(CreatureSnareAttackTest, ExpiryStartsTwentySecondRecovery) {
	Reference<CreatureObject*> target = new CreatureObject();
	Reference<Buff*> buff;
	{
		Locker locker(target);
		CreatureSnareAttackCommand command("creaturesnareattack", nullptr);
		command.onSuccessfulHit(nullptr, target);
		buff = target->getBuff(Long::hashCode(CreatureState::IMMOBILIZED));
		ASSERT_NE(buff, nullptr);
		EXPECT_FLOAT_EQ(buff->getBuffDuration(), 5.f);
	}

	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(target, buff);
	Time before;
	expiry->run();
	Time after;

	Locker locker(target);
	EXPECT_FALSE(target->isSnared());
	EXPECT_FALSE(target->hasBuff(Long::hashCode(CreatureState::IMMOBILIZED)));
	const Time* recovery = target->getCooldownTime("creatureSnareAttackRecovery");
	ASSERT_NE(recovery, nullptr);
	EXPECT_GE(before.miliDifference(*recovery), 20000);
	EXPECT_LE(after.miliDifference(*recovery), 20000);
}

TEST(CreatureSnareAttackTest, ExistingSnareIsNotReplacedOrRemoved) {
	Reference<CreatureObject*> target = new CreatureObject();
	Locker locker(target);
	uint32 snareCRC = Long::hashCode(CreatureState::IMMOBILIZED);
	Reference<StateBuff*> existing = new StateBuff(target, CreatureState::IMMOBILIZED, 30);
	{
		Locker buffLocker(existing);
		target->addBuff(existing);
	}

	CreatureSnareAttackCommand command("creaturesnareattack", nullptr);
	command.onSuccessfulHit(nullptr, target);
	EXPECT_EQ(target->getBuff(snareCRC), existing.get());
	target->clearState(CreatureState::IMMOBILIZED, false);
	EXPECT_EQ(target->getBuff(snareCRC), existing.get());
	EXPECT_TRUE(target->checkCooldownRecovery("creatureSnareAttackRecovery"));
	target->removeBuff(snareCRC);
}

class CreatureObjectTest : public ::testing::Test {
protected:
	const String skillWithSneakAbility = "combat_rifleman_speed_03";
	ServerDatabase* database = nullptr;
	Reference<ZoneServer*> zoneServer;
	Reference<GroundZone*> groundZone;
	Reference<ZoneProcessServer*> processServer;
	AtomicLong nextObjectId;
public:

	CreatureObjectTest() {
		// Perform creation setup here.
		nextObjectId = 1;
		ConfigManager::instance()->loadConfigData();
		ConfigManager::instance()->setProgressMonitors(false);
		auto configManager = ConfigManager::instance();

		database = new ServerDatabase(configManager);
		zoneServer = new ZoneServer(configManager);
		processServer = new ZoneProcessServer(zoneServer);
		groundZone = new GroundZone(processServer, "test_zone");
		groundZone->createContainerComponent();
		groundZone->_setObjectID(1);

		CreaturePosture::instance()->loadMovementData();
	}

	~CreatureObjectTest() {
		// Clean up.
		if (database != nullptr) {
			delete database;
			database = nullptr;
		}

		groundZone = nullptr;
		processServer = nullptr;
		zoneServer = nullptr;
	}

	void SetUp() {
		// Perform setup of common constructs here.
	}

	void TearDown() {
		// Perform clean up of common constructs here.
	}

	Reference<CreatureObject*> createCreatureObject() {
		Reference<CreatureObject*> creature = new CreatureObject();

		creature->setContainerComponent("ContainerComponent");
		creature->setGroundZoneComponent("GroundZoneComponent");
		creature->_setObjectID(nextObjectId.increment());
		creature->initializeContainerObjectsMap();

		return creature;
	}

	Reference<SkillManager*> getSkillManager() {
		Reference<SkillManager*> skillManager = new SkillManager();
		skillManager->loadLuaConfig();
		skillManager->loadClientData();
		return skillManager;
	}
};

TEST_F(CreatureObjectTest, CreatureObjectDoesNotHaveCoverStateAfterCreation) {
	Reference<CreatureObject*> creature = createCreatureObject();

	EXPECT_EQ(creature->hasState(CreatureState::COVER), false);
}

TEST_F(CreatureObjectTest, CreatureObjectIsImmovableWhenTakingCoverWithoutSneak) {
	Reference<CreatureObject*> creature = createCreatureObject();

	Locker locker(creature);
	creature->setPosture(CreaturePosture::UPRIGHT);
	EXPECT_GT(creature->getSpeedMultiplierMod(), 0.f);

	creature->setCoverState();

	EXPECT_EQ(creature->hasState(CreatureState::COVER), true);
	EXPECT_EQ(creature->getSpeedMultiplierMod(), 0.f);
}

TEST_F(CreatureObjectTest, CreatureObjectCanMoveWhenTakingCoverWithSneak) {
	Reference<CreatureObject*> creature = createCreatureObject();
	Reference<SkillManager*> skillManager = getSkillManager();

	Locker locker(creature);
	creature->setPosture(CreaturePosture::UPRIGHT);

	creature->addSkill(skillManager->getSkill(skillWithSneakAbility));
	EXPECT_GT(creature->getSpeedMultiplierMod(), 0.f);

	creature->setCoverState();

	EXPECT_EQ(creature->hasState(CreatureState::COVER), true);
	EXPECT_GT(creature->getSpeedMultiplierMod(), 0.f);
}

TEST_F(CreatureObjectTest, CreatureObjectTakingCoverBeforeLearningSneakAbility) {
	Reference<CreatureObject*> creature = createCreatureObject();
	Reference<SkillManager*> skillManager = getSkillManager();

	Locker locker(creature);
	creature->setPosture(CreaturePosture::UPRIGHT);

	creature->setCoverState();

	EXPECT_EQ(creature->hasState(CreatureState::COVER), true);
	EXPECT_EQ(creature->getSpeedMultiplierMod(), 0.f);

	creature->addSkill(skillManager->getSkill(skillWithSneakAbility));
	EXPECT_EQ(creature->hasState(CreatureState::COVER), true);
	EXPECT_GT(creature->getSpeedMultiplierMod(), 0.f);
}

TEST_F(CreatureObjectTest, CreatureObjectTakingCoverAfterLoosingSneakAbility) {
	Reference<CreatureObject*> creature = createCreatureObject();
	Reference<SkillManager*> skillManager = getSkillManager();

	Locker locker(creature);
	creature->setPosture(CreaturePosture::UPRIGHT);

	creature->addSkill(skillManager->getSkill(skillWithSneakAbility));
	EXPECT_GT(creature->getSpeedMultiplierMod(), 0.f);

	creature->setCoverState();

	EXPECT_EQ(creature->hasState(CreatureState::COVER), true);
	EXPECT_GT(creature->getSpeedMultiplierMod(), 0.f);

	creature->removeSkill(skillManager->getSkill(skillWithSneakAbility));

	EXPECT_EQ(creature->hasState(CreatureState::COVER), true);
	EXPECT_EQ(creature->getSpeedMultiplierMod(), 0.f);
}

TEST_F(CreatureObjectTest, VerifyCreatureObjectSpeedModifiersForDifferentPostures) {
	Reference<CreatureObject*> creature = createCreatureObject();
	Reference<SkillManager*> skillManager = getSkillManager();

	Locker locker(creature);
	creature->setPosture(CreaturePosture::UPRIGHT);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 1.f);
	creature->setPosture(CreaturePosture::CROUCHED);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.5f);
	creature->setPosture(CreaturePosture::PRONE);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.25f);
	creature->setPosture(CreaturePosture::SNEAKING);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.5f);
	creature->setPosture(CreaturePosture::BLOCKING);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::CLIMBING);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.25f);
	creature->setPosture(CreaturePosture::FLYING);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::LYINGDOWN);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.15f);
	creature->setPosture(CreaturePosture::SITTING);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::SKILLANIMATING);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 1.f);
	creature->setPosture(CreaturePosture::DRIVINGVEHICLE);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::RIDINGCREATURE);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::KNOCKEDDOWN);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::INCAPACITATED);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->setPosture(CreaturePosture::DEAD);
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);

	creature->setPosture(CreaturePosture::UPRIGHT);
	creature->setCoverState();
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.f);
	creature->addSkill(skillManager->getSkill(skillWithSneakAbility));
	EXPECT_FLOAT_EQ(creature->getSpeedMultiplierMod(), 0.125f);
}

}
}
}
}
}