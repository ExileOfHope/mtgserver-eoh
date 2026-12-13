/*
 * ArmorColorMenuComponent.h
 *
 *  Created on: 2/4/2013
 *      Author: bluree
 *		Credits: TA & Valk
 */

#ifndef ARMOROBJECTMENUCOMPONENT_H_
#define ARMOROBJECTMENUCOMPONENT_H_
 
#include "WearableObjectMenuComponent.h"
#include "templates/customization/CustomizationVariable.h"

class ArmorObjectMenuComponent : public WearableObjectMenuComponent {
public:

	/**
	 * Fills the radial options, needs to be overriden
	 * @pre { this object is locked }
	 * @post { this object is locked, menuResponse is complete}
	 * @param menuResponse ObjectMenuResponse that will be sent to the client
	 */
	virtual void fillObjectMenuResponse(SceneObject* sceneObject, ObjectMenuResponse* menuResponse, CreatureObject* player) const;

	/**
	 * Handles the radial selection sent by the client, must be overriden by inherited objects
	 * @pre { this object is locked, player is locked }
	 * @post { this object is locked, player is locked }
	 * @param player PlayerCreature that selected the option
	 * @param selectedID selected menu id
	 * @returns 0 if successfull
	 */
	virtual int handleObjectMenuSelect(SceneObject* sceneObject, CreatureObject* player, byte selectedID) const;

	/**
	 * The variable the color picker changes: the second palette color (the first is usually the frame), or the only one.
	 * @returns empty if the item has no palette color
	 */
	static String getColorVariable(const VectorMap<String, Reference<CustomizationVariable*> >& variables);

private:
	static String getColorVariable(SceneObject* sceneObject);

};

#endif /* ARMOROBJECTMENUCOMPONENT_H_ */

