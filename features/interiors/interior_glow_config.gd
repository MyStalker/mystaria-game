class_name InteriorGlowConfig
extends Resource
## How the cursor-reactive glow behaves in an illustrated interior. Distances are logical pixels
## (the game's 1920 x 1080 canvas units), so the look holds at every window size. Defaults are
## the art handoff's approved starting values; tune per interior in its .tres.

@export_group("Reach")
## How far outside an object's outline the cursor may be and still light it up.
@export var activation_px: float = 100.0
## When the cursor sits near two objects, the lit one stays lit until the other is this much
## closer (stops flicker between neighbours such as the casting table and the barrel).
@export var hysteresis_px: float = 14.0

@export_group("Look")
## Radius of the soft spotlight around the cursor that the glow is multiplied by: the edge
## nearest the cursor is brightest, the far side fades out.
@export var falloff_px: float = 140.0
## Thin bright line hugging the outline.
@export var rim_px: float = 2.5
## The rim's profile is soft (Gaussian), never narrower than this (logical px); keeps the line
## smooth where the art is scaled up. R3 glow: was a hard band with 1 px of smoothing.
@export var rim_softness_px: float = 1.25
## Soft halo outside the outline.
@export var glow_px: float = 24.0
@export var colour := Color(1.0, 0.86, 0.52)
## R3 glow: 1.3 / 1.0 with a hard clamp made the outline harsh; softer now, tuned on
## 1920 x 1080 captures, day and night.
@export_range(0.0, 2.0) var rim_strength: float = 0.9
@export_range(0.0, 2.0) var glow_strength: float = 0.7
## The summed light rolls off smoothly towards this instead of being clamped.
@export_range(0.5, 3.0) var soft_limit: float = 1.4
## Subtle warm wash on the object itself (never a flat tint).
@export_range(0.0, 0.5) var wash_strength: float = 0.07

@export_group("Timing")
@export var fade_in_seconds: float = 0.12
@export var fade_out_seconds: float = 0.18
## On a valid click: the whole silhouette flares for this long...
@export var flare_seconds: float = 0.2
## ...then the screen fades over this long into the destination.
@export var transition_seconds: float = 0.3
@export_range(0.0, 3.0) var flare_boost: float = 0.9
## With the cursor on the object the light spreads evenly all round it (like a button); it eases
## between the leaning (near) and the round (on) look over this long.
@export var even_fade_seconds: float = 0.12
## A click pulses the light: one swell and fall over this long, while a ring of light runs out
## from the outline by pulse_ring_px (width pulse_ring_width_px), fading as it goes.
@export var pulse_seconds: float = 0.45
@export var pulse_ring_px: float = 34.0
@export var pulse_ring_width_px: float = 7.0
@export_range(0.0, 2.0) var pulse_ring_strength: float = 0.7

@export_group("Keyboard focus")
## With keyboard / controller focus the light sits at the object's centre with this radius, so
## the whole object reads as selected.
@export var focus_falloff_px: float = 420.0

@export_group("Reduced effects")
## Static thin outline instead of the moving light; fades this fast.
@export var reduced_fade_seconds: float = 0.05
@export var reduced_rim_strength: float = 0.75
## On a click with reduced effects, the thin outline brightens by this share instead of the whole
## silhouette flaring (a soft, steady confirmation; no flash).
@export_range(0.0, 1.0) var reduced_flare_boost: float = 0.5
