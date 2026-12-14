/*
 * ClientCreateCharacterCallback.cpp
 *
 *  Created on: Sep 5, 2009
 *      Author: theanswer
 */

#include "ClientCreateCharacterCallback.h"
#include "server/zone/managers/player/PlayerManager.h"
#include "server/zone/ZoneProcessServer.h"
#include "server/zone/objects/player/Races.h"

void ClientCreateCharacterCallback::parse(Message* message) {
	message->parseAscii(customization);
	message->parseUnicode(characterName);

	message->parseAscii(racefile);
	message->parseAscii(location);

	message->parseAscii(hairobj);
	message->parseAscii(haircust); //grab the hair cust data

	message->parseAscii(profession);

	message->shiftOffset(1); //move past some unknown byte

	height = message->parseFloat();

	if (height < 0.7 || height > 1.5)
		height = 1;


	message->parseUnicode(bio); //get the biography.

	tutflag = message->parseByte(); //tutorial bool.

	parseClothingSet(message);

	int raceID = Races::getRaceID(racefile);
	species = Races::getSpeciesID(raceID);
}

// Clients that offer clothing sets add the name of the set at the end. Without a whole text there, the message counts as
// one without a set.
void ClientCreateCharacterCallback::parseClothingSet(Message* message) {
	int offset = message->getOffset();
	int left = message->size() - offset;

	if (left < 2 || message->parseShort(offset) > left - 2)
		return;

	message->parseAscii(clothingSet);
}

void ClientCreateCharacterCallback::run() {
	if (client->getAccountID() == 0) {
		client->error("character create attempt with account id 0");

		return;
	}

	// client->info("ClientCreateCharacterCallback::run()", true);

	PlayerManager* playerManager = server->getPlayerManager();
	bool success = playerManager->createPlayer(this);

	if (success) {
		client->info("success creating char");
	} else {
		client->info("failed to create char");
	}
}
