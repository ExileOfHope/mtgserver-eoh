#ifndef SYNAPTICSTIMULATIONCOLLARMENUCOMPONENT_H_
#define SYNAPTICSTIMULATIONCOLLARMENUCOMPONENT_H_

#include "TangibleObjectMenuComponent.h"

class SynapticStimulationCollarMenuComponent : public TangibleObjectMenuComponent {
public:
	void fillObjectMenuResponse(SceneObject* sceneObject, ObjectMenuResponse* menuResponse, CreatureObject* player) const override;
	int handleObjectMenuSelect(SceneObject* sceneObject, CreatureObject* player, byte selectedID) const override;
};

#endif
