/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef CUSTOMIZATIONWINDOWCALLBACK_H_
#define CUSTOMIZATIONWINDOWCALLBACK_H_

#include "ObjectControllerMessageCallback.h"

/**
 * The answer to OpenCustomizationWindow: "<variable> <value> " for each color shown, or nothing if the player cancelled.
 * Nothing in it is checked here; ArmorColorKitMenuComponent.lua does that.
 */
class CustomizationWindowCallback : public MessageCallback {
	uint64 itemID;
	String text;

public:
	CustomizationWindowCallback(ObjectControllerMessageCallback* objectControllerCallback) :
			MessageCallback(objectControllerCallback->getClient(), objectControllerCallback->getServer()), itemID(0) {
	}

	void parse(Message* message) {
		message->parseInt();
		itemID = message->parseLong();
		message->parseAscii(text);
	}

	void run();

	uint64 getItemID() const {
		return itemID;
	}

	const String& getText() const {
		return text;
	}
};

#endif /* CUSTOMIZATIONWINDOWCALLBACK_H_ */
