/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef OPENCUSTOMIZATIONWINDOW_H_
#define OPENCUSTOMIZATIONWINDOW_H_

#include "ObjectControllerMessage.h"

/**
 * Opens the client's color window for an item. The client answers with CustomizationWindowCallback.
 * text: "<variable> <lowest> <one past the highest>" for each color, one to four colors, single spaces; -1 is no limit.
 * The 2005 client has no such window and ends with an error on this message; only the newer client may be sent it.
 */
class OpenCustomizationWindow : public ObjectControllerMessage {
public:
	OpenCustomizationWindow(uint64 playerID, uint64 itemID, const String& text) : ObjectControllerMessage(playerID, 0x0B, 0x4CA) {
		insertLong(itemID);
		insertAscii(text);
	}
};

#endif /* OPENCUSTOMIZATIONWINDOW_H_ */
