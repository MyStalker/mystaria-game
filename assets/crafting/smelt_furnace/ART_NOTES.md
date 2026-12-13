# Mystaria smelting furnace | modular pilot

Approved neutral-light watercolor master, preserved at native 1086 × 1448. Separate PNGs are exact pixel partitions of that art; reconstruction verified byte-for-byte before compositing. The divider is an extra independent layer. All furnace station grades share these assets. No runtime dimensions committed because the local smelting implementation was not available in the retrieved main branch.

## Layering
1. Workshop backdrop (not in this pack).
2. Upper/lower chamber backs, then furnace frame, then dynamic crucible, flames, coal and ash in their respective regions.
3. Divider and lower lip above simulation sprites; make sure hit areas and lowest ash remain visible. Tools and interface above as appropriate.

Place cropped assets at the manifest origins relative to the untrimmed master. Frame retains the full master canvas and transparent cutouts. No independent padding added, to maintain exact registration. Use common scaling and pixel-aligned edges to avoid sampling seams; if responsive region dimensions differ, Claude should map each panel and its boundaries consistently. Screenshot proportions are not exact engine coordinates.

## Lighting
The source is intentionally neutral and soot-darkened. The grayscale response map is a candidate for tuning, derived from painted luminance and silhouette. It is not a normal map, shadow map or collision mask. Sample in master coordinates (including offsets for cropped sprites), and use a modest additive or multiplicative-plus-additive light response that preserves pigment texture. Do not multiply transparent coverage twice. Use `fx_firelight_soft.png` as a reusable radial falloff; tint amber/orange and vary intensity based on heat and local fuel. Cold ambient should preserve readability; local light should not affect HUD. Clip chamber light to applicable surfaces and keep gameplay sprites readable. No extra soot mask necessary initially. No baked glow, ticks, text, grade or dynamic simulation objects.

## Validation still required
Confirm actual logical bounds, bellows attachment and clipping rectangles against Claude's current local implementation. Check 1920×1080 and smaller/larger viewports; test lighting at cold, uneven, hot and cooling states. Check divider/lip do not cover coal or ash, and inspect seams and alpha at runtime. The original source includes soft painted edge alpha; visual preview checked, no engine validation performed. Source artwork approval does not equal technical acceptance.
