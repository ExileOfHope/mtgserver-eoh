// Clothing sets at character creation: the name at the end of the create message, and the files with the sets.
#include "gtest/gtest.h"
#include "server/zone/managers/player/creation/ClothingSets.h"
#include "conf/ConfigManager.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/tangible/wearables/WearableObject.h"
#include "server/zone/packets/charcreation/ClientCreateCharacterCallback.h"
#include "templates/SharedTangibleObjectTemplate.h"
#include "templates/creation/SkillDataForm.h"
#include "templates/manager/DataArchiveStore.h"
#include "templates/manager/TemplateManager.h"

#include <string>
#include <vector>

namespace {
// Recorded from the client's own packing code, without a set
const std::vector<uint8> CLIENT_MESSAGE = {
	0x0c, 0x00, 0x74, 0x30, 0x7f, 0xb9, 0x04, 0x00, 0x63, 0x75, 0x73, 0x74, 0x09, 0x00, 0x00, 0x00, 0x4d, 0x00, 0x61, 0x00, 0x72, 0x00, 0x61, 0x00, 0x20, 0x00, 0x4a, 0x00, 0x61, 0x00, 0x64, 0x00,
	0x65, 0x00, 0x27, 0x00, 0x6f, 0x62, 0x6a, 0x65, 0x63, 0x74, 0x2f, 0x63, 0x72, 0x65, 0x61, 0x74, 0x75, 0x72, 0x65, 0x2f, 0x70, 0x6c, 0x61, 0x79, 0x65, 0x72, 0x2f, 0x68, 0x75, 0x6d, 0x61, 0x6e,
	0x5f, 0x66, 0x65, 0x6d, 0x61, 0x6c, 0x65, 0x2e, 0x69, 0x66, 0x66, 0x07, 0x00, 0x62, 0x65, 0x73, 0x74, 0x69, 0x6e, 0x65, 0x34, 0x00, 0x6f, 0x62, 0x6a, 0x65, 0x63, 0x74, 0x2f, 0x74, 0x61, 0x6e,
	0x67, 0x69, 0x62, 0x6c, 0x65, 0x2f, 0x68, 0x61, 0x69, 0x72, 0x2f, 0x68, 0x75, 0x6d, 0x61, 0x6e, 0x2f, 0x68, 0x61, 0x69, 0x72, 0x5f, 0x68, 0x75, 0x6d, 0x61, 0x6e, 0x5f, 0x66, 0x65, 0x6d, 0x61,
	0x6c, 0x65, 0x5f, 0x73, 0x30, 0x31, 0x2e, 0x69, 0x66, 0x66, 0x04, 0x00, 0x68, 0x61, 0x69, 0x72, 0x0d, 0x00, 0x73, 0x63, 0x69, 0x65, 0x6e, 0x63, 0x65, 0x5f, 0x6d, 0x65, 0x64, 0x69, 0x63, 0x00,
	0x00, 0x00, 0xa0, 0x3f, 0x03, 0x00, 0x00, 0x00, 0x62, 0x00, 0x69, 0x00, 0x6f, 0x00, 0x01
};

const std::vector<uint8> MILITARY = { 0x08, 0x00, 0x6d, 0x69, 0x6c, 0x69, 0x74, 0x61, 0x72, 0x79 };

Reference<ClientCreateCharacterCallback*> parseMessage(const std::vector<uint8>& end, uint8 fields = 0x0d) {
	std::vector<uint8> bytes = CLIENT_MESSAGE;
	bytes[0] = end.empty() ? 0x0c : fields;
	bytes.insert(bytes.end(), end.begin(), end.end());

	Message message;
	message.insertStream(reinterpret_cast<const char*>(bytes.data()), bytes.size());
	message.reset();
	message.shiftOffset(6); // the field count and the opcode, read before

	Reference<ClientCreateCharacterCallback*> callback = new ClientCreateCharacterCallback(nullptr, nullptr);
	EXPECT_TRUE(callback->parseMessage(&message));

	return callback;
}

void expectOtherFields(const ClientCreateCharacterCallback* callback) {
	UnicodeString name, biography;
	String race, profession;
	callback->getCharacterName(name);
	callback->getBiography(biography);
	callback->getRaceFile(race);
	callback->getSkill(profession);

	EXPECT_EQ(name.toString(), "Mara Jade");
	EXPECT_EQ(biography.toString(), "bio");
	EXPECT_EQ(race, "object/creature/player/human_female.iff");
	EXPECT_EQ(profession, "science_medic");
	EXPECT_FLOAT_EQ(callback->getHeight(), 1.25f);
	EXPECT_TRUE(callback->getTutorialFlag());
}

std::string chunk(const std::string& tag, const std::string& contents) {
	uint32 size = contents.size();
	std::string result = tag;
	for (int i = 3; i >= 0; --i)
		result += static_cast<char>((size >> (8 * i)) & 0xff);
	return result + contents;
}

std::string form(const std::string& tag, const std::string& contents) {
	return chunk("FORM", tag + contents);
}

std::string text(const std::string& value) {
	return value + '\0';
}

std::string number(int32 value) {
	return std::string(reinterpret_cast<const char*>(&value), 4);
}

std::string item(const std::string& shared, const std::string& server = "", const std::string& end = "") {
	return chunk("ITEM", number(0) + text(shared) + text(server) + end);
}

std::string player(const std::string& name, const std::string& items) {
	return form("PTMP", chunk("NAME", text("object/creature/player/shared_" + name + ".iff")) + items);
}

std::string setFile(const std::string& players) {
	return form("PRFI", form("0000", form("SKLS", "") + players));
}

bool read(ClothingSets& sets, const String& name, std::string data) {
	IffStream stream;

	return stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "test.iff") && sets.readSet(name, &stream);
}

const String HUMAN = "object/creature/player/shared_human_male.iff";
const String RODIAN = "object/creature/player/shared_rodian_male.iff";
const std::string SHIRT = "object/tangible/wearables/shirt/shared_npe_shirt.iff";
const std::string VEST = "object/tangible/wearables/vest/shared_vest_s15.iff";

int readColor(const std::string& end) {
	ClothingSets sets;
	EXPECT_TRUE(read(sets, "elegant", setFile(player("human_male", item(SHIRT, "", end) + item(VEST)))));
	const Vector<ClothingSetItem>* clothes = sets.getItems("elegant", HUMAN);

	if (clothes == nullptr || clothes->size() != 2) {
		ADD_FAILURE() << "the items are not there";
		return -99;
	}

	EXPECT_EQ(clothes->get(0).objectTemplate, "object/tangible/wearables/shirt/npe_shirt.iff");
	EXPECT_EQ(clothes->get(1).color, ClothingSetItem::NO_COLOR);

	return clothes->get(0).color;
}
}

TEST(ClothingSetsTest, MessageWithoutSet) {
	auto callback = parseMessage({});

	EXPECT_TRUE(callback->getClothingSet().isEmpty());
	expectOtherFields(callback);
}

TEST(ClothingSetsTest, MessageWithSet) {
	auto callback = parseMessage(MILITARY);

	EXPECT_EQ(callback->getClothingSet(), "military");
	expectOtherFields(callback);
}

TEST(ClothingSetsTest, BrokenEndCountsAsNoSet) {
	for (const std::vector<uint8>& end : std::vector<std::vector<uint8>>{{0x08}, {0x00, 0x00}, {0x08, 0x00}, {0x08, 0x00, 'm', 'i', 'l'}, {0xff, 0xff, 'm'}}) {
		auto callback = parseMessage(end);

		EXPECT_TRUE(callback->getClothingSet().isEmpty()) << end.size() << " bytes";
		expectOtherFields(callback);
	}
}

TEST(ClothingSetsTest, LongNameIsReadButUnknown) {
	std::vector<uint8> end(2 + 5000, 'a');
	end[0] = 5000 & 0xff;
	end[1] = 5000 >> 8;

	auto callback = parseMessage(end);
	EXPECT_EQ(callback->getClothingSet().length(), 5000);
	expectOtherFields(callback);

	ClothingSets sets;
	ASSERT_TRUE(read(sets, "military", setFile(player("human_male", item(SHIRT)))));
	EXPECT_EQ(sets.getItems(callback->getClothingSet(), HUMAN), nullptr);
}

TEST(ClothingSetsTest, FindsItemsBySetAndPlayer) {
	ClothingSets sets;
	ASSERT_TRUE(read(sets, "military", setFile(player("human_male", item(VEST) + item(SHIRT)) + player("rodian_male", item(VEST)))));
	ASSERT_TRUE(read(sets, "casual", setFile(player("human_male", item(SHIRT)))));
	EXPECT_EQ(sets.size(), 2);

	const Vector<ClothingSetItem>* clothes = sets.getItems("military", HUMAN);
	ASSERT_NE(clothes, nullptr);
	ASSERT_EQ(clothes->size(), 2);
	EXPECT_EQ(clothes->get(0).objectTemplate, "object/tangible/wearables/vest/vest_s15.iff"); // in the order of the file
	EXPECT_EQ(clothes->get(1).objectTemplate, "object/tangible/wearables/shirt/npe_shirt.iff");

	ASSERT_NE(sets.getItems("casual", HUMAN), nullptr);
	EXPECT_EQ(sets.getItems("casual", HUMAN)->size(), 1);
	ASSERT_NE(sets.getItems("military", RODIAN), nullptr);
	EXPECT_EQ(sets.getItems("military", RODIAN)->size(), 1);
}

TEST(ClothingSetsTest, NothingForUnknownNames) {
	ClothingSets sets;
	EXPECT_EQ(sets.getItems("military", HUMAN), nullptr); // no files

	ASSERT_TRUE(read(sets, "military", setFile(player("human_male", item(SHIRT)) + player("rodian_male", ""))));
	EXPECT_EQ(sets.getItems("", HUMAN), nullptr);
	EXPECT_EQ(sets.getItems("Military", HUMAN), nullptr);
	EXPECT_EQ(sets.getItems("creation/clothing_set_military.iff", HUMAN), nullptr);
	EXPECT_EQ(sets.getItems("military", "object/creature/player/human_male.iff"), nullptr);
	EXPECT_EQ(sets.getItems("military", "object/creature/player/shared_chiss_male.iff"), nullptr);
	EXPECT_EQ(sets.getItems("military", RODIAN), nullptr); // an empty entry is no set
}

TEST(ClothingSetsTest, ServerTemplateGoesFirst) {
	ClothingSets sets;
	ASSERT_TRUE(read(sets, "casual", setFile(player("human_male", item(SHIRT, "object/tangible/wearables/shirt/shirt_s04.iff")))));
	ASSERT_NE(sets.getItems("casual", HUMAN), nullptr);
	EXPECT_EQ(sets.getItems("casual", HUMAN)->get(0).objectTemplate, "object/tangible/wearables/shirt/shirt_s04.iff");
}

TEST(ClothingSetsTest, Colors) {
	EXPECT_EQ(readColor(number(0)), 0);
	EXPECT_EQ(readColor(number(139)), 139);
	EXPECT_EQ(readColor(number(255)), 255);
	EXPECT_EQ(readColor(""), ClothingSetItem::NO_COLOR);
	EXPECT_EQ(readColor(number(-1)), ClothingSetItem::NO_COLOR);
	EXPECT_EQ(readColor(number(256)), ClothingSetItem::NO_COLOR);
	EXPECT_EQ(readColor(number(-2)), ClothingSetItem::NO_COLOR);
	EXPECT_EQ(readColor("\x8b"), ClothingSetItem::NO_COLOR); // less than a number
}

TEST(ClothingSetsTest, BrokenFilesAreLeftOut) {
	ClothingSets sets;

	EXPECT_FALSE(read(sets, "a", form("PFDT", form("0000", ""))));
	EXPECT_FALSE(read(sets, "b", form("PRFI", form("0001", ""))));
	EXPECT_FALSE(read(sets, "c", form("PRFI", "")));
	EXPECT_FALSE(read(sets, "d", setFile(player("human_male", chunk("ITEM", number(0) + "object/no_end")))));
	EXPECT_EQ(sets.size(), 0);

	EXPECT_TRUE(read(sets, "e", setFile(player("human_male", item(SHIRT)))));
	EXPECT_EQ(sets.size(), 1);
}

// The sets in the configured archives, worn the way a new character wears them. A new character has no skills.
TEST(ClothingSetsTest, NewCharactersCanWearTheInstalledSets) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	ConfigManager::instance()->setProgressMonitors(false);
	DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());
	TemplateManager* templates = TemplateManager::instance();
	UniqueReference<IffStream*> listStream(templates->openIffFile("creation/clothing_sets.iff"));

	if (listStream == nullptr)
		GTEST_SKIP() << "no clothing sets in the archives";

	if (templates->loadedTemplatesCount == 0)
		templates->loadLuaTemplates();

	SkillDataForm setFiles;
	setFiles.readObject(listStream);
	ClothingSets sets;

	for (int i = 0; i < setFiles.getTotalPaths(); ++i) {
		const String& name = setFiles.getSkillNameAt(i);
		UniqueReference<IffStream*> setStream(templates->openIffFile(setFiles.getPathBySkillName(name)));
		ASSERT_NE(setStream.get(), nullptr) << name.toCharArray();
		EXPECT_TRUE(sets.readSet(name, setStream)) << name.toCharArray();
	}

	EXPECT_EQ(sets.size(), 6);

	uint64 objectID = 900000;
	int players = 0, worn = 0, colored = 0;

	for (const char* species : {"human", "bothan", "ithorian", "moncal", "rodian", "sullustan", "trandoshan", "twilek", "wookiee", "zabrak"}) {
		for (const char* gender : {"male", "female"}) {
			String player = String(species) + "_" + gender + ".iff";
			SharedObjectTemplate* body = templates->getTemplate(("object/creature/player/" + player).hashCode());
			ASSERT_NE(body, nullptr) << player.toCharArray();

			for (int i = 0; i < setFiles.getTotalPaths(); ++i) {
				const String& name = setFiles.getSkillNameAt(i);
				SCOPED_TRACE((name + " " + player).toCharArray());
				const Vector<ClothingSetItem>* clothes = sets.getItems(name, "object/creature/player/shared_" + player);
				ASSERT_NE(clothes, nullptr);
				++players;

				Reference<CreatureObject*> creature = new CreatureObject();
				Locker creatureLocker(creature);
				creature->_setObjectID(++objectID);
				creature->loadTemplateData(body);
				creature->setContainerComponent("PlayerContainerComponent");
				creature->initializeContainerObjectsMap();

				for (int j = 0; j < clothes->size(); ++j) {
					const ClothingSetItem& entry = clothes->get(j);
					SCOPED_TRACE(entry.objectTemplate.toCharArray());
					auto itemTemplate = dynamic_cast<SharedTangibleObjectTemplate*>(templates->getTemplate(entry.objectTemplate.hashCode()));

					if (itemTemplate == nullptr) {
						ADD_FAILURE() << "the server does not know this item";
						continue;
					}

					Reference<WearableObject*> item = new WearableObject();
					Locker itemLocker(item, creature);
					item->_setObjectID(++objectID);
					item->loadTemplateData(itemTemplate);
					item->initializeContainerObjectsMap();

					ASSERT_GT(item->getArrangementDescriptorSize(), 0);
					EXPECT_FALSE(item->hasArrangementDescriptor("hair")); // worn before the clothes

					if (entry.color != ClothingSetItem::NO_COLOR) {
						item->setCustomizationVariable("/private/index_color_1", entry.color, false);
						++colored;
					}

					String reason;
					EXPECT_EQ(creature->canAddObject(item, 4, reason), 0) << reason.toCharArray();

					const Vector<String>* places = item->getArrangementDescriptor(0);
					for (int k = 0; k < places->size(); ++k)
						creature->getSlottedObjects()->put(places->get(k), ManagedReference<SceneObject*>(item.get()));

					++worn;
				}

				creature->getSlottedObjects()->removeAll();

				// The check above must be able to refuse: no Wookiee fits into this shirt
				if (String(species) == "wookiee") {
					Reference<WearableObject*> shirt = new WearableObject();
					Locker shirtLocker(shirt, creature);
					shirt->_setObjectID(++objectID);
					shirt->loadTemplateData(templates->getTemplate(STRING_HASHCODE("object/tangible/wearables/shirt/npe_shirt.iff")));
					shirt->initializeContainerObjectsMap();

					String reason;
					EXPECT_NE(creature->canAddObject(shirt, 4, reason), 0);
				}
			}
		}
	}

	EXPECT_EQ(players, 120);
	EXPECT_GT(worn, 120);
	EXPECT_GT(colored, 0);
	std::cout << players << " characters, " << worn << " items, " << colored << " with a color" << std::endl;
}
