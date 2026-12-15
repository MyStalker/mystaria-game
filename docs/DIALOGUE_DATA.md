# Dialogue data format

**Status: PROPOSAL, pending Quill and Stalker review.** No dialogue data design existed when the
dialogue panel (N01) was built, so this is a small working format to drive the panel. Nothing
here is approved narrative design; rename or replace fields freely after review.

Code: `ui/dialogue/dialogue_def.gd` (`DialogueDef`), `dialogue_library.gd` (`DialogueLibrary`),
`dialogue_runner.gd` (`DialogueRunner`), `dialogue_view.gd` (`DialogueView`). Tests:
`tests/unit/test_dialogue.gd`.

## Why JSON

One file per conversation in `res://data/dialogue/<id>.json`, registered by id the way the `Defs`
autoload registers `.tres` items: add a file, no code change. JSON was chosen over `.tres` because
writers can draft and diff it by hand (branching nodes as nested sub-resources are hard to read in
`.tres`). Godot loads `.json` as a `JSON` resource, so it exports like other data.

## Shape

```json
{
  "id": "vespera_bounty",
  "title": "Dame Vespera: bounty contracts",
  "status": "draft",
  "speakers": {
    "rascal":  { "name": "Rascal", "portrait": "rascal", "side": "left" },
    "vespera": { "name": "Dame Vespera", "portrait": "vespera", "side": "right" }
  },
  "start": "greet",
  "nodes": {
    "greet": {
      "lines": [ { "speaker": "vespera", "expression": "neutral", "text": "{greeting}" } ],
      "choices": [
        { "id": "deliver", "text": "Hand over {captives_text}.", "kind": "quest_turn_in",
          "requires": "has_captives", "event": "bounty_visit", "next": "report" },
        { "id": "leave", "text": "Leave.", "next": "end" }
      ]
    },
    "report": { "lines": [ { "speaker": "vespera", "text": "{report}" } ], "next": "end" }
  }
}
```

| Field | Meaning |
|---|---|
| `id` | Unique conversation id (the library key). |
| `status` | `draft`, `review` or `final`. Draft text is placeholder copy, never approved prose. |
| `speakers` | Speaker id to `name`, `portrait` (portrait id; defaults to the speaker id) and `side` (`left` or `right` in the two-portrait composition). |
| `start` | First node. |
| `nodes.<id>.lines` | Spoken in order: `speaker`, `text`, optional `expression` (default `neutral`). |
| `nodes.<id>.choices` | Shown after the last line. Without offered choices the node goes to `next`. |
| `nodes.<id>.next` | Node after the lines when no choice is offered; `end` (default) closes. |
| choice `id` | Stable within its node (temporary choices are remembered by `<dialogue>/<node>/<choice>`). |
| choice `kind` | `""` (plain), `quest_offer` (yellow, "!") or `quest_turn_in` (yellow, "?"). |
| choice `temporary` | Violet with its mark until chosen once (Plenty Day and other event lines). |
| choice `requires` | Offered only when the owner's flag is true; `!flag` for false. |
| choice `event` | Name sent back to the owning feature when chosen (it does the game work). |
| choice `next` | Node to go to, or `end`. |
| `{name}` in text | Filled from the owner's `vars`; unknown fields stay visible as written. |

`DialogueDef.validate()` reports unknown speakers, missing nodes, empty nodes or choices, bad
kinds, sides and statuses, and duplicate choice ids; `DialogueLibrary.errors()` lists them per file
and the unit tests fail on any.

## Who decides what

- The runner and the view are presentation only. They pick the next line, which choices to show
  (from the owner's `flags`) and how each is highlighted.
- Game state (quests, contracts, events, one-time queues) belongs to the owning feature: it sets
  `flags` and `vars` before opening, handles `event`, and keeps the `seen` dictionary if chosen
  temporary choices must be remembered beyond one conversation (not persisted yet).
- Highlight rules (approved, INTRODUCTORY_QUEST_DESIGN.md): quest choices yellow with "!" (offer)
  or "?" (turn-in); temporary choices violet until first chosen; when both apply, yellow wins and
  both symbols stay. The temporary mark is a small violet diamond: no symbol was specified, so it
  is a placeholder.

## Portraits

A portrait is final art when `assets/portraits/portrait_<id>_<expression>.png` (or
`portrait_<id>_neutral.png`) exists, drawn whole and bottom-aligned. Until then the card is a
placeholder: the shared question-mark portrait with the speaker's name and the current expression
written under it.

## Not covered (open for review)

Conditions beyond single flags, persistence of `seen`, one-time event queues and repeatable
conversations, dialogue history (journal, N02), localisation ids, voice or sound cues, text
reveal animation, and who authors final lines.
