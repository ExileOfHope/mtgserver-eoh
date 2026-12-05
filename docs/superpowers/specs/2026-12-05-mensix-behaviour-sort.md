# Mensix behaviour sort (step 2a)

> **Never push to upstream.** Nothing may be pushed to `upstream` (`ModTheGalaxy/mtgserver`) under any circumstance: no branches, tags, pull requests or reopened pull requests. Push only to `origin` (`ExileOfHope/mtgserver-eoh`), and only when asked.

Status: split and junk dealer change approved. Spike tests passed in game (merchant, animations, mood,
effect, cross-cell walking and chasing after the pathfinder fix); spike removed. 2d runner written with
`must_cantina1` and `must_miner_patrol` enabled, awaiting an in-game check.

## Timeline runner (2d)
All nine NGE sequences are timed loops, so one runner covers them, including the single-actor ones.

| Sequence | Actors | Room(s) | Actions | Loop (s) |
|---|---|---|---|---|
| must_cantina1 | bartender, patron1, patron2 | medium_room_01 | face, animate, walk | 75 |
| must_cantina2 | drunk1 | medium_room_01 | animate, face, run | 120 |
| must_joker | joker1-3 | hall_08 | face, animate, say | 300 |
| must_miner_patrol | patrol1, patrol2 | halls (crosses cells) | walk, face, animate, say | 220 |
| must_mining_traveler | female/male traveler | landing_deck_room | face, animate, say, mood | 600 |
| must_miner1 | miner1 | hub_room | face, animate, walk, effect | 465 |
| must_technician_one | technician1 | small_room_05 | face, animate, walk | 88 |
| must_waiting_one | waiting1 | control_room_02 | face, animate, walk | 271 |
| must_droid2 | droid2, droid3 | small_room_03 | walk | 60.5 |

Runner actions: moveTo (26), faceTo (25), animation (146), say (26), effect (1), setAnimationMood (2), goto (9).

## Mensix screenplay (2b/2c)
- Starting moods: male traveler `sorry`, female traveler `angry`.
- Junk dealer (Mensix Corp. Merchant): NGE uses the generic junk dealer. Proposal: per spawn, set
  `junkDealerGenericConvoTemplate` and the conversable option; shared template unchanged. Approved; implemented, in-game check needed.
- Starting the runner for each sequence.

No independent `CityScreenPlay` routes are needed: every source movement belongs to a sequence.

## Not ported
- Quest conversations (`conversation.*` except the junk dealer's selling), decided 2026-12-04.
- `generic_death` on Pwwoz Pwwa: NPCs cannot be attacked.
- `obi_wan_prelude_quest_grant`: the badge is already the `badge_mensix_mining_facility` area; the quest monitor is quest content.

## Checked offline
- All sequence actors and targets resolve to a spawn or waypoint.
- All say keys exist in `must_joker`, `must_miner_patrol`, `must_mining_traveler` string files in the server TREs.
- 58 of 59 animation names appear in the client `.ash` files; `wft` does not.
- The electric effect file is in the TREs.
- `must_miner_patrol` is used (`patrol1.java` names a nonexistent `must_miner_patrol1`).

## Engine fix found by the spike (`PathFinderManager::findPathFromCellToDifferentCell`)
- Every intermediate path node in a building was dropped: `BuildingObject::getCell(unsigned int)` does not
  override `TangibleObject::getCell(int)`, which returns nullptr. NPCs jumped between rooms.
- The path also went back to the node nearest the start after heading for the next one.
Both affect all buildings. Avatar Platform (Kashyyyk) scripted room-to-room movement depends on this.

## Timing rule for the 2d runner (agreed 2026-12-05, from in-game walk tests)

- A moveTo step is not finished just because its NGE time has passed: wait for the NPC to arrive.
- After arrival, add slack before the next step so the client can finish the walk (per sequence, see below).

## First runner check in game (2026-12-05)
- Cantina and miner patrol movement, facing, speech and exchange timing accepted. Cantina arrival slack
  reduced to 1 s; the patrol keeps 4 s.
- Patrol meeting spacing kept: NGE paths to `patrol_mt1`/`patrol_mt2` exactly, 3.4 m apart.
- Walkers swing to the side door in `hall_04`: the floor file has no direct doorway-to-doorway edge; both
  go through a junction waypoint at (-111.8, 44.6). Approved fix built: cell-to-cell paths drop a junction
  waypoint when a straight walk across that cell's floor passes it. Walks straight in game; chase passed.
- That left long runs up to a doorway taken in one server step (client ran to catch up in `hall_04` and
  `hall_01`). `findNextPosition` now walks toward a point in the next cell of the same building at normal
  speed. Passed in game after the doorway fix below.
- Cantina arrival slack back to 1 s: the clip seen at 1 s is a deliberate NGE animation before the walk.
- Miner patrol: arrival slack 1.5 s; the source's 20 s gap before the meeting (row t=83) cut to 1 s,
  since the arrival hold waits for both miners; 10 s hold at row t=120 so the first miner does not leave
  during the last long line.
- The doorway change first caused rubber banding: a doorway is listed once per cell, and when the two
  points differed very slightly the new cell's point was discarded as already passed, so the NPC stayed
  registered in the old cell (and never counted as arrived, stalling the patrol for the 120 s timeout).
  Fixed with `PathFinderManager::isUncrossedDoorway`. Two full patrol loops passed in game 2026-12-05.
- With no player near, NPCs do not walk: the runner now leaves that time out of the move timeout.

## All sequences enabled (2026-12-05, passed in game)
- All nine sequences run. `drunk1` runs (new Lua binding `AiAgent:setRunning`); travelers start with moods
  male `sorry`, female `angry`.
- Default arrival slack lowered from 4 s to 1.5 s (the 4 s dated from the one-step doorway jumps).
- As in NGE, `must_waiting_one`'s last `moveTo` names no speed, so `waiting1` stays at `wait_goto2`.
