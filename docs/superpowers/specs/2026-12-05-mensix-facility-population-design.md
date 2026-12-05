# Mensix Mining Facility population

> **Never push to upstream.** Nothing may be pushed to `upstream` (`ModTheGalaxy/mtgserver`) under any circumstance: no branches, tags, pull requests or reopened pull requests. Push only to `origin` (`ExileOfHope/mtgserver-eoh`), and only when asked.

## Intent
Populate the Mensix facility (building 700002222) from NGE `som_mining_facility.tab`, then add its ambient behaviour.

## Steps (approved)
1. Static spawns: 37 NPCs and 12 props. The 30 `npe_node` waypoints are kept as unspawned data.
2a. Sort each source behaviour: Mensix screenplay, timeline runner, or not ported. Early spike: one NPC walking
    between cells, and a few animations. Review the junk dealer's vendor function. User approves the list.
2b/2c. Add moods, simple animations and independent walking routes to the Mensix screenplay.
2d. Timeline runner for the multi-actor sequences, connected to the screenplay.
Each step is checked in game before the next.

## Non-goals
Quest conversations and quests (decided 2026-12-04). Changes to shared or generic templates.

## Approaches
- Separate generated data + dedicated screenplay (chosen): matches the interior spawn pattern; behaviour can attach later.
- Add to `MustafarInteriorSpawns`: reuses code, but that is combat respawn logic tied to the dungeons.
- Hand-written `CityScreenPlay` tables: no regeneration, and loses source script/actor identity.

## Step 1 design
- Generator `convert_mustafar_mensix_spawns.py` (shared Mustafar folder) writes `mustafarMensixData.lua`.
- Each row keeps cell, position, yaw, source script, sequencer actor name and sequence table.
- `mustafarMensix.lua` spawns NPCs non-attackable and stationary, with AI left enabled for later movement.
