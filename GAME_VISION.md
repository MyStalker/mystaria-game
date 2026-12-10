# Mystaria — Game Vision
Status: Stage 1 complete; Stage 2 next. Approved game-specific direction as of 2026-12-10; not shared tabletop canon or verified implementation. Read CREATIVE_STUDIO_GUIDE.md first.

## Supreme design ethos
"The most optimal way to play is the most fun way to play."
Minimize tedious repetition and waiting. Progression should remove conquered inconveniences and introduce new challenges. No passive offline production or idle progression.

## Player fantasy and pillars
Story-driven open-world RPG inspired by RuneScape, centered on the rising citizen, wandering adventurer and master artisan.
1. Interdependent progression: combat is essential, not dominant or indefinitely avoidable. Commerce and professions hit regional ceilings; story and combat open new opportunities. Challenges have multiple solutions, not unlimited solutions. A fighter may improve armor, healing magic or potions to overcome a cave expedition.
2. Distinct professional gameplay: unique substantial minigames; avoid identical gameplay across professions (Fantasy Life is a negative reference). Automate mastered repetition, not the adventure.
3. Meaningful exploration: discoveries reward all disciplines through resources, knowledge, equipment, opportunities and relationships.
4. Economic advancement: wealth funds meaningful tools, facilities, property and access.
5. Connections and consequences: factions and relationships create materially different gameplay and story routes (e.g. black market versus local lord), with consequences.
6. Mastery earns agency: design primarily for players doing enough to get by; exceptional broad mastery unlocks ideal story solutions rather than disproportionate additional power. Solutions require actual resources and work, not merely skill checks (e.g. repair a town's industry using materials and labor).

## Protagonist and campaign
Approved protagonist: Rascal, a male Kobold with authored personality and history. In his previous life he was an enthusiastic science hobbyist diagnosed with terminal cancer at eight and died aged 21. Reincarnation offers a future in Mystaria. Irreverent, inquisitive, flirtatious, enterprising, inventive and privately earnest; excessive ambition, concealed vulnerability and intellectual vanity are established flaws. He seeks the limits of his potential, mastery of Mystaria's sciences, wealth to pursue them and legendary Hero status. Choices remain plausible for his character (Geralt reference, not blank slate or self-insert). Humble beginnings with nearly nothing; precise arrival circumstances, playable age/maturity details and tentative Moontouched imprint remain open. Character source: [Rascal Character Profile](https://docs.google.com/document/d/1O3vikR169CmFnJhn2rvXwtRs0Yl-whh5kge_n2Uwjg0/edit).
Branching regional stories with a key finale in each region that enables meaningful progression to the next. Neighboring regions can be visited prematurely but have substantial natural disadvantages (e.g. Scarlands without Clearbreath mask). Optional mini-regions may be disconnected from main story and require environmental preparation (e.g. frozen summit). Physical access is distinct from practical or narrative access. Converging regional branches are a suggested production approach, not a requirement.
Unlimited eventual mastery; equipped gear determines active combat specialization and action availability. Avoid hundreds of simultaneous actions. Equipment switching rules unresolved.

## Campaign and production scope
Approved campaign: begin in the Canopy Kingdoms, progress to the Scarlands, then focus heavily on El Dorado itself. Treasure hunters have sought its true philosopher's stones for centuries; some recovered stones have shaped civilizations. Regional plots center on their legacies while Rascal follows the trail of their discoverers toward the lost city. Finding El Dorado is the last act; penetrating it is a substantial megadungeon. Ending, specific regional plots, supporting cast, stone properties and access mystery remain open. Shared canon anchor: mystaria-codex `20_Nymbrin_Wetcraft_and_Hexen_Canon.md` establishes ancient Nymbrin El Dorado, the Great Taking, true stones violating equivalent exchange, Duskpaw history and surviving ancient homunculi. Recovered true stones are approved game-specific direction, not a shared-canon amendment.

Approved first complete game targets: 15–30 hours for a survivor pursuing necessary progression and the main story; 40–80 hours for a completionist pursuing extensive mastery and optional content. These are natural playstyles, not separate campaigns or difficulty settings. Single-player first; three major campaign territories; depth over breadth in professions; authored settlements, stories and discoveries with reusable systemic gameplay and modular assets; no artificial longevity, daily chores, idle progression or mandatory padding. Use a small representative Canopy vertical slice and replaceable placeholders before expensive production. No fixed regional hour allocation, settlement counts, profession counts or asset budgets yet. Engine, perspective and combat presentation remain open; multiplayer is outside initial scope. Specific vertical-slice content remains to be defined.

## Survival and economy
Meaningful survival simulation; exact needs and rates unresolved. Resting costs the physical journey home and applicable supplies along the way, not idle waiting.
Calculate realistic baseline item values from existing Mystaria economic lore and production costs. Use simple diminishing returns for flooding markets. Author regional advantages for profitable production and skill training based on lore and local resources. Do not build an infinitely flexible procedural economy/world generator. Regional market ceilings motivate onward story progression. Exact pricing, saturation and recovery formulas pending.

## Mastered Production (working name)
One perfect manual result permanently unlocks instant reproduction of that specific recipe at mastered quality, consuming normal required materials and granting full professional XP. Not mastery of entire recipe families. No employee/time-based production as the intended automation mechanism; no offline progression. Batch quantities, tool/facility checks, recipe variants and survival/time accounting details pending.

## Gathering and world structure
Favor mastered extraction plus improved efficiency where appropriate: reduce or skip conquered gathering minigames while retaining effort in locating, accessing and transporting resources. Gathering-specific mechanics may differ.
Authored persistent maps with secrets and renewable resources coexist with procedural harvesting areas tailored to particular regional resources. Wild harvesting areas may contain visible avoidable monsters, hazards and resource opportunities. Major regions, settlements, narrative and economies are authored, not procedurally generated.
Investment in skills, land rights and development can create controlled harvesting areas (e.g. carpentry and managed orchard/woodland) where the player actively harvests without unexpected combat. Other controlled resource types are proposals, not approved specifics.
Resources regenerate through active gameplay progression, not standing still, offline time or idle waiting. Exact qualifying activities and replenishment algorithms unresolved; avoid exploitable repetitive activity counters.

## Flow Mode
Player-toggleable automatic battle resolution without entering a battle screen, including rewards. Configurable risk tolerance is approved. Trivial encounters can be resolved instantly; dangerous enemies remain meaningful. Visible overworld monsters can be avoided; overworld abilities may facilitate escape at resource cost (e.g. pyromancy smokescreen costing mana; exact implementation/canon review pending). Defeating major regional threats may make harvesting areas safer.
Proposed implementation: use shared combat logic/Combat Lab AI where feasible, account for actual combat costs and rewards, interrupt based on player risk and resource thresholds. Exact risk estimator, health/mana/consumable settings, boss exceptions and outcome rules remain open. No fictional encounter examples or UI thresholds are approved numerical rules.
Combat uses current additive d20 foundations; legacy rules archive-only. Digital adaptation subject to later design.

## Roadmap and next steps
1. Game vision (complete): core philosophy, protagonist, campaign direction and production scope approved.
2. Core gameplay loops (next): minute-to-minute, hourly and campaign; refine survival, resource regeneration, crafting, economy and combat.
3. Technical direction: perspective, engine, world architecture, controls and detailed release boundaries; single-player first.
4. Vertical slice: one small representative playable region.
5. Placeholder production: replaceable assets required for testing.
6. Implementation: approved specifications handed to Claude Code.
7. Playtesting: refine fun, economy, balance, progression and usability.

## Resume point
Stage 2: design the minute-to-minute, hour-to-hour and campaign-wide core gameplay loops, beginning with the player's activity cycle and how professions, commerce, survival, exploration and essential combat reinforce each other. Preserve Mastered Production, Flow Mode with configurable risk tolerance, active resource regeneration, authored and procedural harvesting spaces, regional markets and mastery-enabled superior narrative outcomes. Design for survivor completion first, with optional mastery extending the experience. Do not reopen approved decisions without reason. Leave detailed narrative and ending open. No engine, perspective, detailed numerical systems or implementation selected. No implementation or balance tests performed.
