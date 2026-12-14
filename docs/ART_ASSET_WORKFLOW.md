# Mystaria Art Asset Workflow

**Purpose:** preserve approved artwork, prepare reliable production files, and give Claude Code an unambiguous repository source of truth.

## Source-of-truth separation

- **ChatGPT Library:** original generations, experiments, rejected variants, visual references, and preserved source artwork. Never assume a generated image was archived; verify its Library record and persistent `libfile_...` identifier.
- **`MyStalker/mystaria-game`:** approved, prepared production assets, per-family manifests, and the authoritative `ASSET_CATALOGUE.md`. Do not dump every generation or rejected experiment into the game repository.
- **Claude Code:** imports assets, integrates them into Godot, and performs engine-side validation. Quill prepares art, specifications, manifests, and handoffs.

## Approval and status vocabulary

Use explicit, separate states. Approval does not imply technical readiness or implementation.

1. `candidate` — generated and awaiting review.
2. `approved_reference` — approved visual/source reference, not necessarily a runtime texture.
3. `approved_art_pending_engine_validation` — artwork and preparation approved; Godot/runtime validation remains.
4. `implementation_ready` — production files, paths, dimensions, alpha, and manifest are checked and present in the repository.
5. `integrated` — Claude has connected the asset to the game.
6. `verified` — inspected in the running game at relevant resolutions and states.
7. `superseded` — replaced by a later approved version; preserve the old record and file.

Never promote an asset merely because it appears in a package or catalogue. Keep art approval, binary repository presence, engine integration, and runtime verification distinct.

## Required catalogue fields

Every approved asset record must include:

- Stable, unique asset ID.
- Exact original Library filename and persistent Library file ID.
- Intended purpose and family.
- Approval status.
- Repository-relative path once the production file is committed.
- Actual dimensions, file format, colour mode, and alpha/transparency requirements.
- Nine-slice margins, pivot/anchor, stretch rules, or animation requirements where relevant.
- SHA-256 of the prepared repository file.
- Source/provenance and any replacement/supersession relationship.

`ASSET_CATALOGUE.md` is the authoritative cross-family index. Each family should also have an `asset_manifest.json` beside its prepared files.

## Standard production workflow

### 1. Locate and preserve

- Find the exact approved generation in the ChatGPT Library.
- Record its exact filename, Library path, persistent file ID, and approval decision.
- Preserve the original unchanged. Keep useful rejected and experimental versions in the Library.
- Do not rely on chat history, a thumbnail, or a generated filename as proof that the original is still accessible.

### 2. Inspect the actual file

Before editing or exporting, inspect the file bytes:

- Actual file format and dimensions.
- RGB/RGBA mode and whether a genuine alpha channel exists.
- Alpha bounds, transparent safety padding, fringe/matte, and any baked checkerboard.
- Whether text, labels, numbers, grades, or unwanted backdrops are baked into the art.
- Readability at the intended in-game display size.

A checkerboard in a preview does not prove transparency. Never use a checkerboard-baked RGB source as a runtime texture.

### 3. Prepare production files

- Keep the approved original untouched; create a separate prepared export.
- Crop only with a verified layout/grid and preserve the approved silhouette.
- Apply only the required alpha cleanup, padding, sizing, and format conversion.
- Preserve watercolor texture and natural alpha edges. Do not globally remove white/ivory pixels from assets where those pixels are part of the artwork.
- Use lossless PNG; use straight RGBA for isolated transparent art.
- Keep dynamic text, numbers, quantities, grades, and controls out of baked artwork.
- Use stable semantic filenames and do not rename an asset ID when its art is revised.
- Keep reference masters and previews separate from runtime textures.

### 4. Package by family

Use a predictable structure such as:

```text
assets/
  ui/
    <family>/
      <runtime assets>.png
      asset_manifest.json
      README.md
      reference/
      previews/
```

Only include reference masters and previews when they help Claude understand assembly or preserve a meaningful approved reference. Do not include unrelated generations.

The family manifest should contain asset IDs, exact Library filenames and IDs, repository paths, dimensions, alpha properties, technical requirements, approval status, and SHA-256 hashes.

### 5. Import and verify in GitHub

- Read the latest `CREATIVE_STUDIO_GUIDE.md` and `ASSET_CATALOGUE.md` on `main` before changing files.
- Check for existing paths and newer approved replacements. Never overwrite or discard an approved original.
- Extract/import the family at its repository-relative path.
- Verify each file against the manifest: hash, dimensions, format, colour mode, alpha channel, and naming.
- Update `ASSET_CATALOGUE.md` with the repository path and accurate status.
- Commit the binary assets, family manifest, README, and catalogue update together where practical.

If raw bytes cannot be retrieved from the Library, stop and report the exact inaccessible file. Request a re-upload or a prepared transfer package. Do not recreate the artwork from a thumbnail or claim it was transferred.

### 6. Engine validation is a separate milestone

Claude should verify import settings, nine-slice behavior, scaling, anchors, hit regions, focus/disabled states, contrast, and target viewport sizes in the actual Godot renderer. Only then may the record advance to `integrated` or `verified`. Static composites and PNG inspection do not prove runtime behavior.

## Dialogue UI transfer example

The Dialogue UI family is catalogued in `ASSET_CATALOGUE.md`. Its prepared transfer package contains six runtime PNGs, one preservation/reference master, two static previews, an enriched manifest, and import instructions. Its artwork and alpha/dimensions have been inspected, but the binary files must be present in the repository before the family can be marked `implementation_ready`. Godot integration and runtime validation remain separate.

## Preservation rules

- Never replace or delete an approved original without explicit authorization.
- Preserve useful rejected/experimental versions in the Library.
- Do not upload every experimental generation to the game repository.
- Never claim Library storage, GitHub transfer, engine integration, or runtime success without verifying that exact stage.
