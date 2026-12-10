-- The Knight trial runs on RankTrials (rank_trials.lua). These names stay for callers outside the Jedi scripts
-- (the Jedi trainer starts the trial) and for hunt observers that players saved under the old runner.
KnightTrials = ScreenPlay:new {}

function KnightTrials:startKnightTrials(pPlayer)
	return RankTrials:start(pPlayer, "knight")
end

function KnightTrials:notifyKilledHuntTarget(pPlayer, pVictim)
	return RankTrials:notifyKilledHuntTarget(pPlayer, pVictim)
end

function KnightTrials:resetCompletedTrialsToStart(pPlayer)
	RankTrials:restart(pPlayer, "knight")
end
