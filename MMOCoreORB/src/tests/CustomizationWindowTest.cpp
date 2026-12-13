// The armor color kit's window: its two messages, and the colors it can set.
#include "gtest/gtest.h"
#include "server/zone/objects/scene/variables/CustomizationVariables.h"
#include "server/zone/packets/object/CustomizationWindowCallback.h"
#include "server/zone/packets/object/OpenCustomizationWindow.h"

namespace {
const uint64 PLAYER = 0x0000012345678901ULL;
const uint64 ITEM = 0x00000FEDCBA98765ULL;

// What follows the object controller header in the client's answer
void writeAnswer(Message& message, const String& text) {
	message.insertInt(0);
	message.insertLong(ITEM);
	message.insertAscii(text);
	message.reset();
}

class Answer {
	Reference<ObjectControllerMessageCallback*> controller;

public:
	Reference<CustomizationWindowCallback*> window;

	Answer() : controller(new ObjectControllerMessageCallback(nullptr, nullptr)), window(new CustomizationWindowCallback(controller)) {
	}
};
}

TEST(CustomizationWindowTest, OpenMessageHasNgesLayout) {
	const String text = "private/index_color_1 -1 -1";
	OpenCustomizationWindow message(PLAYER, ITEM, text);

	message.setOffset(4); // what every message to a client starts with

	EXPECT_EQ(message.parseShort(), 5);
	EXPECT_EQ(message.parseInt(), 0x80CE5E46u); // ObjControllerMessage
	EXPECT_EQ(message.parseInt(), 0x0Bu);
	EXPECT_EQ(message.parseInt(), 0x4CAu);
	EXPECT_EQ(message.parseLong(), PLAYER);
	EXPECT_EQ(message.parseInt(), 0u);
	EXPECT_EQ(message.parseLong(), ITEM);
	EXPECT_EQ(message.parseShort(), text.length());
	message.shiftOffset(-2);

	String sent;
	message.parseAscii(sent);

	EXPECT_EQ(sent, text);
	EXPECT_FALSE(message.hasData());
}

TEST(CustomizationWindowTest, AnswerIsRead) {
	Message message;
	writeAnswer(message, "private/index_color_1 70 ");

	Answer answer;
	answer.window->parse(&message);

	EXPECT_EQ(answer.window->getItemID(), ITEM);
	EXPECT_EQ(answer.window->getText(), "private/index_color_1 70 ");
}

TEST(CustomizationWindowTest, EmptyAnswerIsRead) {
	Message message;
	writeAnswer(message, "");

	Answer answer;
	answer.window->parse(&message);

	EXPECT_EQ(answer.window->getItemID(), ITEM);
	EXPECT_TRUE(answer.window->getText().isEmpty());
}

TEST(CustomizationWindowTest, TruncatedAnswerThrows) {
	Message message;
	message.insertInt(0);
	message.insertLong(ITEM);
	message.insertShort(500);
	message.insertInt(0);
	message.reset();

	Answer answer;

	EXPECT_ANY_THROW(answer.window->parse(&message));
}

TEST(CustomizationWindowTest, ColorsSurviveSaving) {
	const int16 values[] = {0, 1, 254, 255};

	CustomizationVariables variables;

	for (int i = 0; i < 4; ++i)
		variables.setVariable((uint8)(i + 1), values[i]);

	String saved;
	variables.getData(saved);

	CustomizationVariables loaded;
	loaded.parseFromClientString(saved);

	ASSERT_EQ(loaded.size(), 4);

	for (int i = 0; i < 4; ++i)
		EXPECT_EQ(loaded.get((uint8)(i + 1)), values[i]);
}
