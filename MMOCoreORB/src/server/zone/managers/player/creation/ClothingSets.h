/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions.
*/

#ifndef CLOTHINGSETS_H_
#define CLOTHINGSETS_H_

#include "engine/engine.h"
#include "engine/util/iffstream/IffStream.h"
#include "engine/util/iffstream/chunks/form/Form.h"

namespace server {
namespace zone {
namespace managers {
namespace player {
namespace creation {

class ClothingSetItem {
public:
	enum { NO_COLOR = -1 };

	String objectTemplate;
	int color; // /private/index_color_1, NO_COLOR keeps the item's own color

	ClothingSetItem() : color(NO_COLOR) {
	}

	ClothingSetItem(const String& templateName, int index) : objectTemplate(templateName), color(index) {
	}

	bool toBinaryStream(ObjectOutputStream* stream) {
		return objectTemplate.toBinaryStream(stream) && TypeInfo<int>::toBinaryStream(&color, stream);
	}

	bool parseFromBinaryStream(ObjectInputStream* stream) {
		return objectTemplate.parseFromBinaryStream(stream) && TypeInfo<int>::parseFromBinaryStream(&color, stream);
	}
};

/**
 * The clothes a player can choose at character creation, by set name and client player template
 * (creation/clothing_set_*.iff, in the layout of the profession defaults).
 */
class ClothingSets : public Logger {
	typedef VectorMap<String, Vector<ClothingSetItem> > ItemsByTemplate;

	VectorMap<String, ItemsByTemplate> sets;

public:
	ClothingSets() : Logger("ClothingSets") {
		sets.setNoDuplicateInsertPlan();
	}

	/**
	 * Reads one set. A file that can't be read leaves the set out.
	 * @return true if the set was added.
	 */
	bool readSet(const String& name, IffStream* iffStream) {
		try {
			Chunk* file = iffStream->openForm('PRFI');
			Chunk* version = file != nullptr ? iffStream->openForm('0000') : nullptr;

			if (version == nullptr) {
				error() << "clothing set " << name << " has an unknown layout";
				return false;
			}

			ItemsByTemplate items;
			items.setNoDuplicateInsertPlan();

			for (uint32 i = 0; i < version->getChunksSize(); ++i) {
				Chunk* child = version->getChunk(i);

				// The skills (SKLS) of these files are empty
				if (child->isFORM() && static_cast<Form*>(child)->getFormType() == 'PTMP')
					readPlayerTemplate(name, child, items);
			}

			return sets.put(name, items) != -1;
		} catch (const Exception& e) {
			error() << "could not read clothing set " << name << ": " << e.getMessage();
		}

		return false;
	}

	/**
	 * @param name the name from the client, anything can be in it.
	 * @return the items to wear, or nullptr without a set of that name or without clothes for that player template.
	 */
	const Vector<ClothingSetItem>* getItems(const String& name, const String& clientTemplate) const {
		int set = sets.find(name);

		if (set == -1)
			return nullptr;

		const ItemsByTemplate& items = sets.elementAt(set).getValue();
		int player = items.find(clientTemplate);

		if (player == -1 || items.elementAt(player).getValue().isEmpty())
			return nullptr;

		return &items.elementAt(player).getValue();
	}

	int size() const {
		return sets.size();
	}

private:
	void readPlayerTemplate(const String& setName, Chunk* form, ItemsByTemplate& items) {
		String playerTemplate;
		Vector<ClothingSetItem> clothes;

		for (uint32 i = 0; i < form->getChunksSize(); ++i) {
			Chunk* child = form->getChunk(i);

			if (child->getChunkID() == 'NAME')
				child->readString(playerTemplate);
			else if (child->getChunkID() == 'ITEM')
				clothes.add(readItem(setName, child));
		}

		items.put(playerTemplate, clothes);
	}

	ClothingSetItem readItem(const String& setName, Chunk* chunk) {
		String sharedTemplate, serverTemplate;

		chunk->readInt(); // arrangement
		chunk->readString(sharedTemplate);
		chunk->readString(serverTemplate);

		if (serverTemplate.isEmpty())
			serverTemplate = sharedTemplate.replaceFirst("shared_", "");

		int color = ClothingSetItem::NO_COLOR;

		if (chunk->size() - chunk->getOffset() >= 4)
			color = chunk->readInt();

		if (color < ClothingSetItem::NO_COLOR || color > 255) {
			warning() << "clothing set " << setName << " has the unknown color " << color << " for " << serverTemplate;
			color = ClothingSetItem::NO_COLOR;
		}

		return ClothingSetItem(serverTemplate, color);
	}
};

}
}
}
}
}

using namespace server::zone::managers::player::creation;

#endif /* CLOTHINGSETS_H_ */
