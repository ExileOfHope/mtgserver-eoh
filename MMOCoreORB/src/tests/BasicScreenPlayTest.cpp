/*
 * BasicScreenPlayTest.cpp
 *
 *  Created on: Aug 10, 2013
 *      Author: TheAnswer
 */

#ifndef BASICSCREENPLAYTEST_CPP_
#define BASICSCREENPLAYTEST_CPP_

#include "gtest/gtest.h"
#include "server/zone/managers/director/DirectorManager.h"
#include "conf/ConfigManager.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/creature/ai/AiAgent.h"
#include "server/zone/objects/creature/buffs/Buff.h"
#include "templates/creature/SharedCreatureObjectTemplate.h"
#include "templates/params/creature/CreatureAttribute.h"

class BasicScreenPlayTest : public ::testing::Test {
public:

	BasicScreenPlayTest() {
		// Perform creation setup here.
		ConfigManager::instance()->loadConfigData();
	}

	~BasicScreenPlayTest() {
		// Clean up.
	}

	void SetUp() {
		// Perform setup of common constructs here.
	}

	void TearDown() {
		// Perform clean up of common constructs here.
	}
};

TEST_F(BasicScreenPlayTest, ScreenPlayLuaInitialize) {
	DirectorManager::DEBUG_MODE = 1;

	lua_State* L = DirectorManager::instance()->getLuaInstance()->getLuaState();

	ASSERT_EQ(*lua_version(L), 503) << "Wrong version of Lua Installed: " << *lua_version(L) << ". Required version: " << 503;
	EXPECT_EQ(DirectorManager::instance()->runScreenPlays(), 0);
}

TEST_F(BasicScreenPlayTest, MustafarCaveControllersLoadWithNativeBindings) {
	DirectorManager::DEBUG_MODE = 1;
	Lua* lua = DirectorManager::instance()->getLuaInstance();
	ASSERT_EQ(DirectorManager::instance()->runScreenPlays(), 0);
	ASSERT_TRUE(lua->runFile("scripts/screenplays/dungeon/mustafar_trials/mustafarUplinkCave.lua"));
	ASSERT_TRUE(lua->runFile("scripts/screenplays/dungeon/mustafar_trials/mustafarObiwanCave.lua"));
	ASSERT_TRUE(lua->runString(R"(
		assert(type(MustafarUplinkCave.start) == "function")
		assert(type(MustafarObiwanCave.startFight) == "function")
		assert(type(MustafarObiwanCrystalMenuComponent.handleObjectMenuSelect) == "function")
		assert(type(MustafarInstances.resetHandlers.uplink_cave) == "function")
		assert(type(MustafarInstances.resetHandlers.obiwan_crystal_cave) == "function")
		assert(type(readStringPairWithObjectLocks) == "function")
		assert(type(createObserver) == "function")
		assert(type(createEvent) == "function")
	)"));

	Reference<CreatureObject*> player = new CreatureObject();
	Reference<AiAgent*> agent = new AiAgent();
	Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
	Vector<int> baseHAM;
	for (int i = 0; i < 9; ++i)
		baseHAM.add(100);
	templateData->setBaseHAM(baseHAM);
	const uint32 unrelatedCRC = STRING_HASHCODE("mustafar_cave_loading_unrelated");
	{
		Locker locker(player);
		player->loadTemplateData(templateData);
		Reference<Buff*> unrelated = new Buff(player, unrelatedCRC, 500, BuffType::OTHER);
		Locker buffLocker(unrelated);
		unrelated->setSkillModifier("private_attack_accuracy", 25);
		player->addBuff(unrelated);
	}
	lua_State* state = lua->getLuaState();
	lua_pushlightuserdata(state, player.get());
	lua_setglobal(state, "nativeCavePlayer");
	lua_pushlightuserdata(state, agent.get());
	lua_setglobal(state, "nativeCaveAgent");
	ASSERT_TRUE(lua->runString(R"(
		local player = CreatureObject(nativeCavePlayer)
		local agent = AiAgent(nativeCaveAgent)
		assert(type(player.applyObiwanCrystalBuff) == "function")
		assert(type(player.removeObiwanCrystalBuff) == "function")
		assert(type(player.inflictDamage) == "function")
		assert(type(agent.setScriptDamageImmune) == "function")
		assert(type(agent.setScriptNonlethalDamage) == "function")
		assert(type(agent.healPrimaryHAMIfOutOfCombat) == "function")
		assert(type(agent.addTimedSkillModBuff) == "function")
	)"));
	for (uint32 event : {ObserverEventType::PLAYERKILLED, ObserverEventType::LOGGEDOUT, ObserverEventType::ZONESWITCHED}) {
		SCOPED_TRACE(event);
		ASSERT_TRUE(lua->runString(R"(
			CreatureObject(nativeCavePlayer):applyObiwanCrystalBuff()
			for _, event in ipairs({PLAYERKILLED, LOGGEDOUT, ZONESWITCHED}) do
				createObserver(event, "MustafarObiwanCave", "onOwnerBuffCleanup", nativeCavePlayer)
			end
		)"));
		Locker locker(player);
		EXPECT_EQ(player->getMaxHAM(CreatureAttribute::HEALTH), 9100);
		player->notifyObservers(event, nullptr, 0);
		EXPECT_FALSE(player->hasBuff(STRING_HASHCODE("mustafar_obiwan_crystal_buff")));
		EXPECT_EQ(player->getMaxHAM(CreatureAttribute::HEALTH), 100);
		EXPECT_TRUE(player->hasBuff(unrelatedCRC));
		EXPECT_EQ(player->getSkillMod("private_attack_accuracy"), 25);
		EXPECT_TRUE(player->getObservers(ObserverEventType::PLAYERKILLED).isEmpty());
		EXPECT_TRUE(player->getObservers(ObserverEventType::LOGGEDOUT).isEmpty());
		EXPECT_TRUE(player->getObservers(ObserverEventType::ZONESWITCHED).isEmpty());
	}
}

TEST_F(BasicScreenPlayTest, ContainerIdSnapshotSurvivesRemovalAndInsertion) {
	DirectorManager::DEBUG_MODE = 1;
	Lua* lua = DirectorManager::instance()->getLuaInstance();
	Reference<SceneObject*> container = new SceneObject();
	Reference<SceneObject*> first = new SceneObject();
	Reference<SceneObject*> second = new SceneObject();
	Reference<SceneObject*> replacement = new SceneObject();
	{
		Locker locker(container);
		container->initializeContainerObjectsMap();
	}
	lua_State* state = lua->getLuaState();
	lua_pushlightuserdata(state, container.get());
	lua_setglobal(state, "nativeSnapshotContainer");
	ASSERT_TRUE(lua->runString("assert(#SceneObject(nativeSnapshotContainer):getContainerObjectIds() == 0)"));
	{
		Locker locker(container);
		container->putInContainer(first, 1001);
		container->putInContainer(second, 1002);
	}
	ASSERT_TRUE(lua->runString("containerSnapshot = SceneObject(nativeSnapshotContainer):getContainerObjectIds()"));
	{
		Locker locker(container);
		container->removeFromContainerObjects(0);
		container->putInContainer(replacement, 1003);
	}
	ASSERT_TRUE(lua->runString(R"(
		assert(#containerSnapshot == 2 and containerSnapshot[1] == 1001 and containerSnapshot[2] == 1002)
		local current = SceneObject(nativeSnapshotContainer):getContainerObjectIds()
		assert(#current == 2 and current[1] == 1002 and current[2] == 1003)
	)"));
}

#endif /* BASICSCREENPLAYTEST_CPP_ */
