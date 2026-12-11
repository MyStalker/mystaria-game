# UI reference direction

Author decisions, 2026-12-10 (local). Approved reference direction, not final layouts or implementation.

- Melvor Idle 2: excellent multi-tag item classification, filters (including profession and equipment), acquisition sources and uses for each item.
- RuneScape: primary profession interface reference; select the strongest version. RS3 modern skill guides are Quill's recommended starting point, not a separately approved version choice.
- Divinity: Original Sin 2: environmental indicators; retain Mystaria's own approved environmental mechanics.
- Pathfinder: Wrath of the Righteous: inspectable d20 combat log; retain current additive Mystaria rules, not Pathfinder formulas.
- Ni no Kuni: primary visual reference; purple Shimmer should be a significant part of the visual identity.
- Hades: primary dialogue and portrait interface reference.
- Baldur's Gate 3 remains a research reference for tactical interface and tooltips.

## Proposed details (not yet approved)
Derive item source/use relationships from recipe, gathering, merchant and loot data; multi-tag filters, clickable cross-references, shared encyclopedia and spoiler-aware discovery. Distinguish item definition tags from instance state. Use actual combat resolution events for expandable log entries and avoid exposing hidden enemy information. Investigate RS3 skill guides, categorized level unlocks and requirements. Explore purple framing and accents with illustrated parchment and restrained brass; exact palette and component layouts remain open. Placeholders first, shared component library, functional testing before decorative skin.

## Status
Reference direction approved; HUD/menu/dialogue milestone remains open (7/10). No implementation or shared canon changes.

## Author approval: item inspection
The author approves the proposed item relationship and filtering approach, with a specific revision: favor recognizable symbols over text, expose item source/use and tag information directly on mouseover rather than requiring a submenu. Labels and accessible inspection remain available. Keep the searchable encyclopedia as a separate reference, not a prerequisite for inspecting an item. Exact symbols and layout remain open.

## Functional interface milestone complete
Author approved all twelve functional interface areas: exploration HUD, tactical HUD, inventory/equipment, item compendium, character development, professions, commerce, home/storage, dialogue, journal/manuals, settings/accessibility, professional minigames. Detailed approvals reside in owning design documents. Settings categories: gameplay, controls, interface, accessibility, audio, automation; independent UI/text sizing, accessible inspection, reduced effects, essential visual equivalents for audio, configurable animation speeds, existing penalty-free minigame clock settings. Ordinary containers first for automatic drinking, checkbox disables automatic implement drinking; Flow Mode independently configurable HP damage and mana expenditure cutoffs (see owning docs). Mining uses overworld HUD with contextual durability, targeting footprints, directional prospector and structural warning overlays without revealing concealed contents. Crafting shares step bar, working stamina, paused Guide, speed setting, station-specific work areas, result review, manual/repetition/transmutation cost previews. Use existing grade scheme S gold/A green/B yellow/C red/F dark cross, always show letters, across item and crafting UI. Wireframes are design approval, not verified implementation; exact tuning/defaults and art remain open. Supersedes earlier milestone-open status: overall design checklist 8/10 complete, supporting carpentry/cooking deferred, art style/technical asset specifications and definitive asset manifest next. Preserve placeholders-first approach; no additional features authorized.
