/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef JEDIMEDITATION_H_
#define JEDIMEDITATION_H_

// The two Jedi meditations. Force Recovery (/forceRecovery, from Force Synergy IV) triples Force regen while it runs;
// Force Meditate (/forceMeditate, from the Meditative Discipline trial reward) gives the visions in
// MeditativeDiscipline.h, must be started sitting on the ground and gives no regen bonus. Each runs as a pending task
// under its own name; Power Boost and the posture-change cleanup treat both as Jedi meditation.
namespace JediMeditation {

constexpr const char* FORCE_RECOVERY_TASK = "forcerecovery";
constexpr const char* FORCE_MEDITATE_TASK = "forcemeditate";

constexpr const char* TASKS[] = {FORCE_RECOVERY_TASK, FORCE_MEDITATE_TASK};
constexpr int TASK_COUNT = 2;

constexpr int FORCE_RECOVERY_REGEN_MULTIPLIER = 3;

constexpr const char* NOT_SITTING_MESSAGE = "@jedi_rank_trials:meditate_not_sitting";

// Only Force Recovery speeds up Force regen, and only while the player is still in the meditate state.
inline int forceRegenMultiplier(bool meditating, bool inForceRecovery) {
	return meditating && inForceRecovery ? FORCE_RECOVERY_REGEN_MULTIPLIER : 1;
}

// Force Meditate starts only when sitting on the ground (NGE's /meditate rule); a chair doesn't count.
inline bool canStartForceMeditate(bool sitting, bool sittingOnChair) {
	return sitting && !sittingOnChair;
}

// TaskHolder: a CreatureObject, or a test fake with containsPendingTask.
template <class TaskHolder>
bool isInJediMeditation(TaskHolder& holder) {
	for (int i = 0; i < TASK_COUNT; ++i) {
		if (holder.containsPendingTask(TASKS[i]))
			return true;
	}

	return false;
}

}

#endif /* JEDIMEDITATION_H_ */
