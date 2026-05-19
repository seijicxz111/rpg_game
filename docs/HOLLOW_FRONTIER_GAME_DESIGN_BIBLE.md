# Hollow Frontier Game Design Bible

Version: 1.5

This document is the working roadmap for Hollow Frontier. New implementation work should follow this direction unless a later design note explicitly changes it.

## Current Implemented Systems

| System | Description | Priority | Status |
| --- | --- | --- | --- |
| Critical Hit System | 15% base crit chance, 2x damage, floating CRIT sprite, extra screen shake | HIGH | Done |
| Floating Text | CRIT sprite pops above enemy, fades, and floats upward | MED | Done |
| Health / Stamina / XP Bars | HUD bars driven by player signals, stamina regen with delay | HIGH | Done |
| Enemy State Machine | Orc AI with Idle, Wander, Chase, Attack states | HIGH | Done |
| Combo Attack System | 3-hit combo, input buffering, stamina cost on hit 3 | HIGH | Done |
| Hit Pause | 1-3 frame freeze on crits/heavy hits for stronger impact | HIGH | Done |
| Parry / Riposte System | Parry negates front-facing hits, opens a 0.5s golden riposte window, and guarantees next attack crit | HIGH | Done |
| Knockback & Hurt States | Player and enemy knockback, hurt animations, invincibility frames | HIGH | Done |
| Camera Shake | Screen shake on hit, stronger on crits | MED | Done |
| Item Drop System | Orc drops items on death with drop table and chance values | HIGH | Done |
| Persistent Room Drops | Runtime item drops persist by room scene and restore at their last dropped position | HIGH | Done |
| Chest Loot Drops | One-time chests spawn item/gold drops with burst animation, then disappear permanently | HIGH | Done |
| Inventory System | 20-slot typed inventory, stacking, consumable use on click, drag-to-drop into world | HIGH | Done |
| Inventory UI | Grid UI with icons, quantity labels, tooltips, close button | HIGH | Done |
| Item Database | Central item registry with id, name, description, icon, type, effects | HIGH | Done |
| Scene Transition | SceneTransition autoload swaps active room scenes with fade, entry markers, and runtime player handoff | HIGH | Done |
| Room State Persistence | Dropped items, defeated enemies, bosses, and opened chests persist per room; chest state survives cave/world transitions | HIGH | Done |
| Merchant Shop | Buy/sell/sell-all flow, separate buy/sell buttons, keyboard/controller navigation | HIGH | Done |
| DEX Combat Scaling | DEX affects attack speed, accuracy, evasion, crit chance, and crit damage with caps | HIGH | Done |
| Miss / Dodge Feedback | MISS and DODGED floating text for accuracy/evasion and dodge iframe outcomes | MED | Done |
| Player Locomotion | Acceleration, deceleration, run state, sprint stamina drain, attack/roll buffering | HIGH | Done |
| Enemy Collision Cleanup | Enemy/enemy collision, boss body blockers, y-sorted rendering, contact spacing | HIGH | Done |
| Stats UI | Node-driven stats window with HP/XP/stamina bars and live value updates | HIGH | Done |
| Frog Boss Final Moveset | Frog boss uses chase pressure, shotgun spit, poison spit, mud slam, dive/rise, phase two tuning, and tadpole pressure | HIGH | Done |
| Poison Projectile VFX / DoT | Poison spit uses projectile trail particles, hit particles, deferred collision shutdown, player poison body particles, and poison damage over time | HIGH | Done |
| Tadpole Jump Minions | Phase two tadpoles leap at the player and despawn after landing, hit, or miss | MED | Done |
| Mushroom Mob | Slow cave enemy with contact damage, attack-animation spore burst, lingering poison cloud, and randomized spore particles | HIGH | Done |
| Mob / Boss Separation | Shared enemy separation steering keeps mobs and bosses from stacking; mobs avoid bosses more strongly than bosses avoid mobs | HIGH | Done |
| Player Hit Invulnerability Balance | Post-hit invulnerability reduced from 1.5s to 0.45s while keeping hurt lock, dodge, and parry behavior intact | HIGH | Done |
| Blacksmith Weapon Upgrade | Reusable blacksmith station opens a node-driven UI, spends gold/orc materials, persists weapon level, adds flat weapon damage to player attacks, and has a nearby starter supply chest for first-upgrade testing | HIGH | Done |

## Current Development Agenda

1. Combat polish validation:
   - playtest reduced player post-hit invulnerability against orcs, slimes, mushrooms, and bosses
   - verify mob/boss separation does not cause jitter or unnatural sliding in crowded fights
   - final pass parry timing against normal enemies and bosses
   - improve enemy attack readability with clearer telegraphs where needed
2. Mushroom and frog boss playtest/tuning:
   - tune mushroom spore range, cooldown, poison damage, and particle readability
   - tune shotgun spread, poison pressure, mud linger duration, dive timing, and phase two tadpole spawn rate
   - verify poison particles and player body poison particles are readable without clutter
   - verify tadpoles despawn correctly after hit or miss
3. Expand authored rooms:
   - finish cave layout later
   - wire every placed door to a target scene and entry marker
   - verify return paths and checkpoint/death behavior from each room
4. Blacksmith validation:
   - verify blacksmith placement near merchant feels readable
   - verify starter supply chest drops enough material for weapon +1
   - tune exported gold/bone/fang upgrade costs
   - decide whether weapon upgrades remain flat damage only or become a fuller equipment system

## Current Known Warnings / Next Tasks

- Godot headless on Windows can log `Failed to read the root certificate store`; this is currently harmless.
- Inherited scenes may warn that nodes were modified from inside an instance. Re-save affected scenes in the editor after layout edits.
- Frog boss particle scale/fade is scene-driven through `GPUParticles2D` process materials, gradients, and curves; tune those resources in the inspector instead of code.
- Headless forced quit can print resource leak warnings during teardown; treat as a warning unless it also appears during normal editor play.
- Enemy attack readability is the next combat pass after mob/boss tuning.

## Combat Roadmap

### Core Combat Mechanics

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Parry System | Right mouse or F enters parry; successful parry negates hit, staggers normal enemies, supports boss direct attacks, flashes gold, and opens guaranteed-crit riposte | HIGH | Done |
| Dodge Roll | I-frames, stamina cost, shadow afterimage left behind, DODGED feedback on successful iframe avoidance | HIGH | Done |
| Combo Finisher | 3rd hit sends enemies flying with a shockwave effect | MED | Planned |
| Aerial Attack | Jump then attack for a downward slam | MED | Planned |
| Charged Heavy Attack | Hold attack to charge, release ground slam hitting nearby enemies | MED | Planned |
| Execute | Below 15% HP enemy shows prompt, press for instant kill and bonus loot | MED | Planned |
| Weak Points | Hit enemy from behind for guaranteed critical hit | HIGH | Planned |
| Counter Window | Implemented as parry riposte window after successful parry; enemy telegraph polish still planned | HIGH | In Progress |
| Blood Stacks | Each hit builds a meter, at max unleash burst attack | MED | Planned |
| Rage Mode | Taking enough damage temporarily powers up the player | LOW | Planned |
| Weapon Arts | Each weapon type has a unique special move on long press | LOW | Planned |

### Status Effects

| Effect | Description | Priority | Status |
| --- | --- | --- | --- |
| Burn | Fire attacks apply damage over time with flame VFX | MED | Planned |
| Poison | Frog poison spit applies player DoT, green tint, body particles, and floating poison tick damage | HIGH | Done |
| Slow | Frog mud slam applies a lingering movement slow zone | MED | Done |
| Stun | Lightning attacks briefly stun enemy | MED | Planned |
| Status Icons HUD | Small icons above enemy showing active effects | MED | Planned |

### Enemy Behavior

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Orc Enrage | Below 30% HP, glows red, faster speed, hits harder | HIGH | Planned |
| Mob / Boss Separation | Shared steering pushes enemies away from each other and makes normal mobs avoid bosses more strongly | HIGH | Done |
| Pack Behavior | Orcs call for backup when health drops low | MED | Planned |
| Flanking AI | Enemies try to surround the player | MED | Planned |
| Enemy Memory | Enemy remembers last seen player position and checks that spot | LOW | Planned |
| Fear System | Weak enemies run away when player is overwhelmingly powerful | LOW | Planned |
| Elite Variants | Random chance to spawn as elite, bigger, glowing, better loot | HIGH | Planned |
| Patrol Routes | Enemies follow set patrol paths instead of random wander | MED | Planned |
| Mimics | Rare item drops that are actually enemies in disguise | LOW | Planned |

### Enemy Types

| Enemy | Description | Priority | Status |
| --- | --- | --- | --- |
| Orc | Current melee enemy with chase, attack, wander states | HIGH | Done |
| Mushroom | Slow cave enemy with contact damage and close-range spore poison cloud | HIGH | Done |
| Goblin | Fast, weak, low HP, attacks in groups | HIGH | Planned |
| Troll | Slow, high HP, heavy knockback, telegraphed attacks | HIGH | Planned |
| Shaman | Ranged magic, keeps distance, buffs other enemies | MED | Planned |
| Boss Enemies | Multi-phase frog/orc boss fights with unique attacks and body blockers | HIGH | In Progress |

### Frog Boss Final Moveset

| Skill | Role | Phase Behavior | Status |
| --- | --- | --- | --- |
| Chase Pressure | Keeps the player moving between attacks without letting the boss body overlap the player | Both phases, faster in phase two | Done |
| Shotgun Spit | Wide long-range burst that punishes standing still | Phase one uses base pellet count; phase two adds pellets and spread tuning | Done |
| Poison Spit | Long-range projectile that applies poison damage over time | Phase one fires one pellet; phase two fires a three-shot spread | Done |
| Mud Slam | Melee AOE that leaves a lingering slow zone | Both phases; phase two uses larger radius and stronger slow | Done |
| Dive / Swim / Rise | Repositioning attack with rise AOE knockup | Both phases; phase two swims faster and updates target briefly while submerged | Done |
| Tadpoles | Phase two pressure minions | Tadpoles jump at the player, then despawn after hit, landing, or miss | Done |

### Poison Projectile Behavior

- Trail uses `TrailParticles` while the projectile is moving.
- On hit, collision is disabled deferred, projectile visuals are hidden, trail emission stops, and `PoisonHitParticles` emits.
- Poison metadata applies DoT to targets that support `apply_poison`.
- Player poison feedback uses `PoisonBodyParticles` on the player body while poison is active.
- No full trail sprite or blur/glow texture is used; all projectile feedback is particle-based and pixel-art friendly.

### Mushroom Mob Behavior

- Wanders slowly until the player enters aggro range.
- Uses contact damage through the existing `HurtBox` / `HitBox` flow.
- When the player enters spore trigger range, plays directional `attack_*` animation, puffs with a tween, and emits a lingering spore cloud.
- Spore cloud applies poison immediately if the player is inside the radius, then refreshes poison on tick while the player remains inside.
- Spore particles randomize per burst with varied green/yellow-green/yellow colors, size ranges, and generated pixel-dot shapes.
- Mushroom tuning stays exported: aggro range, trigger range, linger duration, poison tick damage/interval/count, cooldown, walk speed, and particle pixel size range.

### Combat Feedback

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Hit Pause | Freeze game briefly on crits and heavy/high-knockback hits for impact | HIGH | Done |
| Player Hit Invulnerability | Post-hit invulnerability is short enough to punish mistakes without removing hurt recovery readability | HIGH | Done |
| Combo Counter | Floating number showing current combo streak | MED | Planned |
| Particle Effects | Blood/spark particles on hit, explosion on death | MED | Planned |
| Dynamic Music | Music shifts from calm to intense during combat | MED | Planned |

## World And Exploration

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Area Transition | Connected rooms with black fade, player/inventory/runtime state persists | HIGH | Done |
| Bonfire / Checkpoint | Interact to heal, set respawn point, respawn scene path persists across rooms | HIGH | In Progress |
| Fog of War | Dark unexplored areas reveal as player walks | MED | Planned |
| Day/Night Cycle | World tint shifts, affects spawns and NPC dialogue | MED | Planned |
| Weather Effects | Rain and fog affecting visibility and atmosphere | LOW | Planned |
| Hidden Rooms | Breakable walls reveal secret areas with rare loot | MED | Planned |
| Second Biome | Cave room exists and is connected; room authoring still in progress | HIGH | In Progress |
| Verticality | Platforms, ladders, elevated areas | MED | Planned |

## Interactables

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Treasure Chests | One-time persistent chests using node-driven sprites/loot; opened state survives world/cave transitions; locked/trapped variants still planned | HIGH | Done |
| Shrines | Pray for random buff or curse, risk/reward | MED | Planned |
| Ancient Tablets | Lore collectibles unlocking story background | LOW | Planned |
| Wanted Posters | Bounty hunts on named elite enemies | MED | Planned |
| Levers & Plates | Open doors, reveal secrets, trigger traps | MED | Planned |
| Graves | Read epitaphs, some drop items on interaction | LOW | Planned |

## NPCs And Story

### NPC Types

| NPC | Description | Priority | Status |
| --- | --- | --- | --- |
| Blacksmith | Upgrade weapons using gold and crafting materials through a reusable station UI | HIGH | Done |
| Merchant | Buy/sell/sell-all items using gold dropped by enemies | HIGH | Done |
| Alchemist | Brew potions from gathered ingredients | MED | Planned |
| Quest Giver | Assign kill/collect objectives tracked in quest log | HIGH | In Progress |
| Guild Master | Assign daily bounty quests with scaling rewards | MED | Planned |
| Oracle | Hints at upcoming areas and boss weaknesses | LOW | Planned |
| Wandering Merchant | Appears randomly in different areas each day | MED | Planned |
| Captured NPC | Rescue from enemies, joins hub area | MED | Planned |
| Rival Ghost | Mimics a recorded playthrough of your runs | LOW | Planned |

### Story Systems

| System | Description | Priority | Status |
| --- | --- | --- | --- |
| Dialogue System | Typewriter text box, portrait display, branching choices | HIGH | In Progress |
| Quest System | Kill/collect objectives, tracked in quest log; deeper quest chains still planned | HIGH | In Progress |
| Reputation System | Factions react differently based on actions | MED | Planned |
| Morality Choices | Spare or kill captured enemies, affects world state | MED | Planned |
| NPC Schedules | NPCs move, sleep, eat, only available at certain times | LOW | Planned |
| Environmental Story | Notes, burned villages, bones in patterns | MED | Planned |
| Branching Endings | Multiple endings based on choices | LOW | Planned |

## Progression Systems

### Character Growth

| System | Description | Priority | Status |
| --- | --- | --- | --- |
| XP & Leveling | XP from kills, level-up points, XP bar integration | HIGH | Done |
| Stat Allocation | STR, AGI, VIT, DEX, INT allocation with debug reset helper | HIGH | Done |
| Save System | ConfigFile autoload persists HP, XP, inventory, position, room scene, room drops, defeated enemies, chest flags | HIGH | Done |
| Passive Skill Tree | Web of nodes for crit chance, stamina max, move speed, etc. | HIGH | Planned |
| Equipment System | Weapon, armor, helmet, accessory slots with stats | HIGH | Planned |
| Crafting System | Combine drops into gear using Anvil/Alchemy Table sprites | HIGH | Planned |
| Weapon Durability | Weapons degrade over time, repair at blacksmith | MED | Planned |
| Title System | Achievements like Orc Slayer grant bonuses | MED | Planned |
| Mastery System | Use weapon type enough to unlock weapon art | MED | Planned |
| Prestige / NG+ | Carry over some progression into harder mode | LOW | Planned |

### Economy

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Gold Currency | Dropped by enemies/chests, persistent room drops, used at merchant | HIGH | Done |
| Rare Crystals | Boss drops only, used for powerful upgrades | MED | Planned |
| Black Market | Powerful cursed items | LOW | Planned |
| Market Fluctuation | Merchant prices change based on sold goods | LOW | Planned |

## Signature Features

### World Reactivity

- Scar System: each player death adds a permanent cosmetic scar.
- Echo Enemies: the enemy that killed the player leaves a stronger ghost echo at that location.
- Hunger for Combat: stamina regen slows when the player avoids fighting for too long.
- World Reacts to Kills: clearing enemies changes area behavior and safety.
- Orc Camps Expand: ignored camps grow harder but more rewarding.
- Ecosystem: animals flee from combat sounds, predators hunt prey.
- Seasons: visual and gameplay changes over in-game weeks.
- Player Grave: death location leaves a marker for recovering lost gold.

### Loot And Risk/Reward

- Loot Curse: rare drops can be stronger but carry a downside.
- Mimic Items: some pickups are enemies in disguise.
- Wanted Posters: named elite variants with unique behavior and bounty rewards.

### Meta And Replayability

- Combo Memory: track most-used combo and name it after repeated use.
- Monster Codex: enemy lore, stats, and drop tables unlock through kills.
- Death Statistics: death screen shows kill count, damage dealt, time played, cause.
- Achievement Hunting: hidden milestones for unusual feats.
- Daily Challenge: fixed-seed dungeon floor with optional leaderboard.
- Boss Rush Mode: fight all bosses back to back.
- Endless Wave Mode: escalating waves with scoring.

## UI And Quality Of Life

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Minimap | Corner map showing explored areas | MED | Planned |
| Quest Tracker HUD | Current objective shown on screen corner | HIGH | In Progress |
| Quest Log UI | Full quest list with active/completed quest details | HIGH | Done |
| Item Pickup Toast | Popup notification when item enters inventory | MED | Done |
| Buff/Debuff Icons | Icons on HUD showing active status effects | MED | Planned |
| Screen Effects | Low HP vignette and heartbeat sound | MED | Planned |
| Death Screen | Kill count, damage dealt, time played, cause of death | MED | Planned |
| Photo Mode | Pause and screenshots with filters | LOW | Planned |
| Speedrun Timer | Optional HUD timer and ghost replay | LOW | Planned |

## Technical Features

| Feature | Description | Priority | Status |
| --- | --- | --- | --- |
| Save System | ConfigFile autoload for inventory, XP, position, flags, scene path, room drops, defeated enemies, chest state | HIGH | Done |
| Scene Transition | SceneTransition autoload with fade, entry markers, active room root, and persistent state | HIGH | Done |
| Object Pooling | Reuse enemies/drops instead of instantiate/free constantly | MED | Planned |
| Chunk Loading | Load nearby areas only | LOW | Planned |
| Replay System | Record inputs and play back runs | LOW | Planned |
| JSON Modding | Expose item database and enemy stats to external JSON | LOW | Planned |

## Skill Tree

The skill tree should be a web-style layout with four class paths plus a hybrid center. Deep nodes require real gameplay milestones, not only level-ups.

### STR Path: Warrior

| Node | Effect | Unlock Requirement | Status |
| --- | --- | --- | --- |
| Heavy Strikes | Attack damage +5% | Level 3 | Planned |
| Bone Crusher | Knockback force +25% | 20 orc kills | Planned |
| Brutal Combo | Hit 3 of combo deals 3x damage | Level 6 | Planned |
| Execute | Instant kill enemies below 20% HP | 50 orc kills + Brutal Combo | Planned |
| Berserker | Below 30% HP, attack +30% | Beat first boss | Planned |
| Titan | Max HP +40, move speed -5% | Level 15 + Berserker | Planned |

### DEX Path: Rogue

| Node | Effect | Unlock Requirement | Status |
| --- | --- | --- | --- |
| Swift Feet | Move speed +10% | Level 3 | Planned |
| Shadow Step | Dodge leaves afterimage confusing enemies | 10 successful dodges | Planned |
| Crit Mastery | Crit chance +8% | Level 6 | Planned |
| Backstab | Hitting from behind guarantees crit | 30 crits landed | Planned |
| Phantom | Dodge stamina cost -50% | Level 12 + Shadow Step | Planned |
| Death Mark | Crits apply bleed damage over time | Beat Rogue Trial | Planned |

### RNG Path: Archer

| Node | Effect | Unlock Requirement | Status |
| --- | --- | --- | --- |
| Eagle Eye | Projectile range +20% | Level 5 | Planned |
| Piercing Shot | Arrows pass through enemies | 25 ranged kills | Planned |
| Multishot | Every 5th shot fires 3 arrows | Level 8 + Piercing Shot | Planned |
| Trap Master | Place snare traps on ground | Craft 1 trap | Planned |
| Rain of Arrows | Special volley hitting wide area | Level 12 + Multishot | Planned |
| Hunters Mark | Tagged enemy takes +20% damage from all sources | Beat Hunter Trial | Planned |

### INT Path: Mage

| Node | Effect | Unlock Requirement | Status |
| --- | --- | --- | --- |
| Spark | Unlock basic magic attack | Find magic tome item | Planned |
| Mana Pool | Add Mana bar alongside Stamina bar | Level 5 + Spark | Planned |
| Elemental Affinity | Fire/Ice/Lightning deal +15% damage | 20 spell kills | Planned |
| Spell Combo | Casting after melee hit costs -50% mana | Level 10 | Planned |
| Arcane Burst | Charged spell hits nearby enemies | 50 spell kills | Planned |
| Rift Walk | Teleport short distance instead of dodge | Beat Mage Trial | Planned |

### Hybrid Center

| Node | Effect | Unlock Requirement | Status |
| --- | --- | --- | --- |
| Adventurer | XP gain +10% | Level 2 | Planned |
| Treasure Hunter | Gold find +15% | Open 10 chests | Planned |
| Survivor | Heal 3 HP on every kill | 100 total kills | Planned |
| Dual Path | Unlock 1 node from a second class path | Level 10 + 200 kills | Planned |
| Overclock | All cooldowns -20% | Level 15 | Planned |
| Legend | Unlock Title System | Complete all class trials | Planned |

### Class Trials

- Warrior Trial: survive 3 waves of elite orcs with no dodge roll.
- Rogue Trial: kill 10 enemies in under 60 seconds.
- Hunter Trial: defeat a boss using only ranged attacks.
- Mage Trial: defeat a magic-immune boss using spell combos only.

### Requirement Types

- Level requirement checked against player level.
- Kill count requirement tracked per enemy type.
- Node prerequisite requires owned adjacent/prerequisite node.
- Story flag set when boss defeated or trial completed.
- Item requirement can consume a Skill Crystal or tome.

## Recommended Build Order

### Phase 1: Foundation

1. Save System: done.
2. Area Transition + Scene Fade: done.
3. XP & Leveling: done.
4. Bonfire / Checkpoint: implemented, still needs full multi-room validation.
5. Room State Persistence: drops/enemies/chests done, doors/triggers next.

### Phase 2: World And Story

1. Dialogue System: base system exists; polish and branching remain.
2. Quest System: kill/collect objectives exist; quest chains remain.
3. Merchant NPC: buy/sell/sell-all done.
4. Blacksmith NPC: weapon upgrade station implemented; equipment expansion remains future work.

### Phase 3: Deep Combat

1. Parry + Dodge Roll: core feel upgrade done; tune timing/readability during playtests.
2. Status Effects: poison exists on frog poison spit and mushroom spore cloud; mud slow exists on frog boss. Burn and stun remain future content.
3. Enemy Spacing: mob/boss separation is implemented; playtest crowd behavior and tune exported separation values.
4. Orc Enrage State: below 30% HP.
5. New Enemy Types: Goblin, Troll, Shaman.
6. Boss Combat Polish: frog boss final moveset is implemented; next pass is tuning damage, cooldowns, telegraphs, hit pause consistency, and parry/riposte readability.

### Phase 4: Progression Depth

1. Equipment System: weapon, armor, helmet, accessory.
2. Crafting System: Anvil + Alchemy Table.
3. Skill Tree: passive upgrades.
4. Title System + Monster Codex.

### Phase 5: Polish And Unique Features

1. Scar System + Echo Enemies.
2. World Reactivity: kills affect areas.
3. Loot Curse System.
4. Combo Memory + Combat Log.
5. Death Screen + Statistics.
6. Daily Challenge + Boss Rush.
