## v13 Y4: the pilot carries the game's strongest accents, so it reads first in every frame: a mint visor
## band (lit, the colour of air) and signal-orange rings round the upper arms and thighs. The parts are
## modelled in tools/blender/pilot_scan.py ("Visor" and "Stripe" materials); their colours are set here, and
## the suit worn never tints them.
class_name PilotLook
extends RefCounted

const VISOR := Color(0.15, 1.0, 0.68)
const STRIPE := Color(1.0, 0.36, 0.06)
## How brightly the visor glows.
const VISOR_GLOW := 1.5
## The pilot_body.glb materials of the accents, each with its colour.
const PARTS := {"Visor": VISOR, "Stripe": STRIPE}


## 0 … 1: how much of its colour `c` keeps through the breath pass's grey outside air, the same as the
## accent test in game/breath.gdshader (strongly saturated and bright).
static func accent(c: Color) -> float:
	var hi := maxf(c.r, maxf(c.g, c.b))
	var sat := (hi - minf(c.r, minf(c.g, c.b))) / maxf(hi, 0.0001)
	return smoothstep(0.55, 0.8, sat) * smoothstep(0.3, 0.55, hi)


## v14 N2: a co-op player's colour as their stripes wear it: pushed as saturated and bright as the accents
## need to keep their colour through the grey outside air (accent), hue unchanged; a grey (Hull white)
## stays grey.
static func stripe_of(c: Color) -> Color:
	if c.s < 0.1:
		return c
	return Color.from_hsv(c.h, maxf(c.s, 0.9), maxf(c.v, 0.85))
