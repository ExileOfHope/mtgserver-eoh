
#ifndef JEDIROBEATTIBUTELISTCOMPONENT_H_
#define JEDIROBEATTIBUTELISTCOMPONENT_H_

#include "server/zone/objects/tangible/wearables/RobeObject.h"
#include "server/zone/objects/scene/components/AttributeListComponent.h"
#include "server/zone/objects/player/components/EquipHamBonus.h"

class JediRobeAttributeListComponent: public AttributeListComponent {
public:

	/**
	 * Attribute name to value for every positive, non-private skill mod on a robe, template and wearable combined.
	 * Force pool and regeneration keep their own labels; every other mod is listed as an ordinary skill mod bonus.
	 */
	static VectorMap<String, int> getModAttributes(const VectorMap<String, int>* templateMods, const VectorMap<String, int>* wearableMods) {
		VectorMap<String, int> totals;
		totals.setAllowOverwriteInsertPlan();
		totals.setNullValue(0);

		for (const auto mods : {templateMods, wearableMods}) {
			for (int i = 0; i < mods->size(); ++i) {
				const String& mod = mods->elementAt(i).getKey();

				if (!mod.beginsWith("private_"))
					totals.put(mod, totals.get(mod) + mods->elementAt(i).getValue());
			}
		}

		VectorMap<String, int> attributes;
		attributes.setNullValue(0);

		for (int i = 0; i < totals.size(); ++i) {
			const String& mod = totals.elementAt(i).getKey();
			int value = totals.elementAt(i).getValue();

			if (value <= 0)
				continue;

			if (mod == "jedi_force_power_max")
				attributes.put("jedi_robe_power", value);
			else if (mod == "jedi_force_power_regen")
				attributes.put("jedi_robe_regen", value);
			else
				attributes.put("cat_skill_mod_bonus.@stat_n:" + mod, value);
		}

		return attributes;
	}

	/**
	 * Fills the Attributes
	 * @pre { this object is locked }
	 * @post { this object is locked, menuResponse is complete}
	 * @param menuResponse ObjectMenuResponse that will be sent to the client
	 */
	void fillAttributeList(AttributeListMessage* alm, CreatureObject* creature, SceneObject* object) const {

		ManagedReference<RobeObject*> robe = cast<RobeObject*> (object);
		if (robe == nullptr) {
			return;
		}

		int maxCondition = robe->getMaxCondition();

		if (maxCondition > 0) {
			StringBuffer cond;
			cond << maxCondition << "/" << maxCondition;

			auto config = ConfigManager::instance();

			if (robe->isForceNoTrade()) {
				cond << config->getForceNoTradeMessage();
			}

			alm->insertAttribute("condition", cond);
		}

		int volume = robe->getVolume();

		if (volume > 0) {
			alm->insertAttribute("volume", volume);
		}

		String rankRequired = robe->getSkillRequired();

		if (!rankRequired.isEmpty() && rankRequired != "force_title_jedi_rank_02") {
			alm->insertAttribute("jedi_rank_required", "@skl_n:" + rankRequired);
		}

		auto attributes = getModAttributes(robe->getTemplateSkillMods(), robe->getWearableSkillMods());

		for (const char* label : {"jedi_robe_regen", "jedi_robe_power"}) {
			if (attributes.contains(label))
				alm->insertAttribute(label, "+" + String::valueOf(attributes.get(label)));
		}

		int healthBonus = EquipHamBonus::get(robe, CreatureAttribute::HEALTH);
		int actionBonus = EquipHamBonus::get(robe, CreatureAttribute::ACTION);

		if (healthBonus != 0)
			alm->insertAttribute("cat_skill_mod_bonus.@att_n:health", healthBonus);

		if (actionBonus != 0)
			alm->insertAttribute("cat_skill_mod_bonus.@att_n:action", actionBonus);

		for (int i = 0; i < attributes.size(); ++i) {
			const String& name = attributes.elementAt(i).getKey();

			if (name.beginsWith("cat_skill_mod_bonus."))
				alm->insertAttribute(name, attributes.elementAt(i).getValue());
		}
	}
};

#endif /* JEDIROBEATTIBUTELISTCOMPONENT_H_ */
