/*
 * CommandLuaTest.cpp
 *
 *  Created on: 20/10/2013
 *      Author: victor
 */

#include "gtest/gtest.h"
#include "gmock/gmock.h"

#include "templates/manager/DataArchiveStore.h"
#include "server/zone/managers/objectcontroller/command/CommandConfigManager.h"
#include "server/zone/managers/objectcontroller/command/CommandList.h"
#include "conf/ConfigManager.h"
#include "server/zone/objects/creature/commands/CombatQueueCommand.h"
#include "server/zone/objects/creature/commands/BmTrampleCommand.h"
#include "server/zone/objects/creature/commands/CreatureAreaAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureAreaBleedingCommand.h"
#include "server/zone/objects/creature/commands/CreatureBlindAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureDizzyAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureFireAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureIntimidationAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureKnockdownAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureMeleeAttackCommand.h"
#include "server/zone/objects/creature/commands/CreaturePoisonAttackCommand.h"
#include "server/zone/objects/creature/commands/CreaturePostureDownAttackCommand.h"
#include "server/zone/objects/creature/commands/CreaturePostureUpAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureSnareAttackCommand.h"
#include "server/zone/objects/creature/commands/CreatureStunAttackCommand.h"

class CommandLuaTest : public ::testing::Test {
public:
	Vector<uint32> animList;
	Logger logger;
	CommandConfigManager* man;
	CommandList* list;

	CommandLuaTest() : logger("CommandLuaTest") {
		// Perform creation setup here.
		ConfigManager::instance()->loadConfigData();
		DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());
		man = new CommandConfigManager(nullptr);
		list = new CommandList();
	}

	~CommandLuaTest() {
		delete man;
		delete list;
	}

	void SetUp() {
		// Perform setup of common constructs here.
	}

	void TearDown() {
		// Perform clean up of common constructs here.
	}

	void loadAnimList();
};

TEST_F(CommandLuaTest, LoadCommandLuas) {
	man->registerSpecialCommands(list);
	man->loadSlashCommandsFile();

	ASSERT_EQ(CommandConfigManager::ERROR_CODE, 0);
}

TEST_F(CommandLuaTest, CreatureAttackCommandsResolveToTheirHandlers) {
	man->registerSpecialCommands(list);

	EXPECT_NE(dynamic_cast<BmTrampleCommand*>(man->createCommand("bm_trample")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureBlindAttackCommand*>(man->createCommand("creatureblindattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureDizzyAttackCommand*>(man->createCommand("creaturedizzyattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureFireAttackCommand*>(man->createCommand("creaturefireattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureIntimidationAttackCommand*>(man->createCommand("creatureintimidationattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureKnockdownAttackCommand*>(man->createCommand("creatureknockdownattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureMeleeAttackCommand*>(man->createCommand("creaturemeleeattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreaturePoisonAttackCommand*>(man->createCommand("creaturepoisonattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreaturePostureDownAttackCommand*>(man->createCommand("creatureposturedownattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreaturePostureUpAttackCommand*>(man->createCommand("creaturepostureupattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureSnareAttackCommand*>(man->createCommand("creaturesnareattack")), nullptr);
	EXPECT_NE(dynamic_cast<CreatureStunAttackCommand*>(man->createCommand("creaturestunattack")), nullptr);
}

TEST_F(CommandLuaTest, BmTrampleLoadsWithConeAndStunConfiguration) {
	man->registerSpecialCommands(list);
	man->loadSlashCommandsFile();

	CombatQueueCommand* command = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand("bm_trample"));
	ASSERT_NE(command, nullptr);
	EXPECT_TRUE(command->isConeAction());
	EXPECT_EQ(command->getConeAngle(), 60);
	EXPECT_EQ(command->getConeRange(), 30);
	EXPECT_EQ(command->getRange(), 30);
	ASSERT_EQ(command->getStateEffects()->size(), 1);
	EXPECT_EQ(command->getStateEffect(CommandEffect::STUN).getStateLength(), 3);
	EXPECT_EQ(command->getStateEffect(CommandEffect::STUN).getStateChance(), 85);
}

TEST_F(CommandLuaTest, CreatureConeAttackLoadsAsConeInsteadOfRadialAttack) {
	man->registerSpecialCommands(list);
	ASSERT_TRUE(man->loadSlashCommandsFile());
	auto* cone = dynamic_cast<CreatureAreaAttackCommand*>(list->getSlashCommand("creatureconeattack"));
	auto* radial = dynamic_cast<CreatureAreaAttackCommand*>(list->getSlashCommand("creatureareaattack"));
	ASSERT_NE(cone, nullptr);
	ASSERT_NE(radial, nullptr);
	EXPECT_TRUE(radial->isAreaAction());
	EXPECT_FALSE(cone->isAreaAction());
	EXPECT_TRUE(cone->isConeAction());
	EXPECT_EQ(cone->getRange(), 15);
	EXPECT_EQ(cone->getConeRange(), 15);
	EXPECT_EQ(cone->getConeAngle(), 30);
	EXPECT_EQ(cone->getDamageMultiplier(), radial->getDamageMultiplier());
	EXPECT_EQ(cone->getPoolsToDamage(), radial->getPoolsToDamage());
}

TEST_F(CommandLuaTest, CreatureBleedingLoadsAsSingleTargetWithAreaBleedEffect) {
	man->registerSpecialCommands(list);
	ASSERT_TRUE(man->loadSlashCommandsFile());
	auto* single = dynamic_cast<CreatureAreaBleedingCommand*>(list->getSlashCommand("creaturebleeding"));
	auto* radial = dynamic_cast<CreatureAreaBleedingCommand*>(list->getSlashCommand("creatureareableeding"));
	ASSERT_NE(single, nullptr);
	ASSERT_NE(radial, nullptr);
	EXPECT_TRUE(radial->isAreaAction());
	EXPECT_FALSE(single->isAreaAction());
	EXPECT_FALSE(single->isConeAction());
	EXPECT_FALSE(single->isSplashDamage());

	ASSERT_EQ(single->getDotEffects()->size(), 1);
	ASSERT_EQ(radial->getDotEffects()->size(), 1);
	const auto& bleed = single->getDotEffects()->get(0);
	const auto& original = radial->getDotEffects()->get(0);
	EXPECT_EQ(bleed.getDotType(), original.getDotType());
	EXPECT_EQ(bleed.getDotPool(), original.getDotPool());
	EXPECT_EQ(bleed.isDotDamageofHit(), original.isDotDamageofHit());
	EXPECT_EQ(bleed.getDotChance(), original.getDotChance());
	EXPECT_EQ(bleed.getDotStrength(), original.getDotStrength());
	EXPECT_EQ(bleed.getDotDuration(), original.getDotDuration());
	EXPECT_EQ(bleed.getDotPotency(), original.getDotPotency());
	EXPECT_EQ(bleed.getPrimaryPercent(), original.getPrimaryPercent());
	EXPECT_EQ(bleed.getSecondaryPercent(), original.getSecondaryPercent());
	const auto& defenses = original.getDefenderStateDefenseModifiers();
	ASSERT_EQ(bleed.getDefenderStateDefenseModifiers().size(), defenses.size());
	for (int i = 0; i < defenses.size(); ++i)
		EXPECT_EQ(bleed.getDefenderStateDefenseModifiers().get(i), defenses.get(i));
}

// This ensures that nobody inserts an invalid animation name, or uses an invalid generation type
TEST_F(CommandLuaTest, CheckAnimationCRCS) {
	loadAnimList();

	HashTableIterator<uint32, Reference<QueueCommand*> > iter = list->iterator();

	while (iter.hasNext()) {
		Reference<QueueCommand*> command = iter.getNextValue();

		if (command->isCombatCommand()) {
			CombatQueueCommand* combatCommand = command.castTo<CombatQueueCommand*>();
			uint8 animType = combatCommand->getAnimType();
			String commandName = combatCommand->getQueueCommandName();

			if (animType == CombatQueueCommand::GENERATE_NONE) {
				String anim = combatCommand->getAnimationString();
				if(!anim.isEmpty()) {
					ASSERT_TRUE(animList.contains(anim.hashCode()));
				}
			} else if (animType == CombatQueueCommand::GENERATE_RANGED) {
				String anim = combatCommand->generateAnimation(CombatManager::HIT_HEAD, 50, 25);
				ASSERT_TRUE(anim.endsWith("_light_face"));
				ASSERT_TRUE(animList.contains(anim.hashCode()));

				anim = combatCommand->generateAnimation(CombatManager::HIT_HEAD, 50, 200);
				ASSERT_TRUE(anim.endsWith("_medium_face"));
				ASSERT_TRUE(animList.contains(anim.hashCode()));

				anim = combatCommand->generateAnimation(CombatManager::HIT_BODY, 50, 25);
				ASSERT_TRUE(anim.endsWith("_light"));
				ASSERT_FALSE(anim.contains("_face"));
				ASSERT_TRUE(animList.contains(anim.hashCode()));

				anim = combatCommand->generateAnimation(CombatManager::HIT_BODY, 50, 200);
				ASSERT_TRUE(anim.endsWith("_medium"));
				ASSERT_FALSE(anim.contains("_face"));
				ASSERT_TRUE(animList.contains(anim.hashCode()));
			} else if (animType == CombatQueueCommand::GENERATE_INTENSITY) {
				String anim = combatCommand->generateAnimation(CombatManager::HIT_BODY, 50, 25);
				ASSERT_TRUE(anim.endsWith("_light"));
				ASSERT_FALSE(anim.contains("_face"));
				ASSERT_TRUE(animList.contains(anim.hashCode()));

				anim = combatCommand->generateAnimation(CombatManager::HIT_BODY, 50, 200);
				ASSERT_TRUE(anim.endsWith("_medium"));
				ASSERT_FALSE(anim.contains("_face"));
				ASSERT_TRUE(animList.contains(anim.hashCode()));
			}
		}
	}
}

void CommandLuaTest::loadAnimList() {

	IffStream *stream = DataArchiveStore::instance()->openIffFile("combat/combat_manager.iff");

	ASSERT_TRUE(stream != nullptr);

	stream->openForm('CBTM');
	stream->openForm('0002');
	Chunk *form = nullptr;
	try {
		while((form = stream->openForm('ENTR'))) {
			String str;
			form->getChunk(0)->readString(str);
			animList.add(str.hashCode());
			stream->closeForm('ENTR');
		}
	} catch (...) {
		// end of list throws exception
	}

	stream->closeForm('0002');
	stream->closeForm('CBTM');
	delete stream;
}
