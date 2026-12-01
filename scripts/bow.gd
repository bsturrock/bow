class_name Bow
extends RefCounted
## Bow stats (web upgrades.js createBow). The bench and perks rebuild from these later.


static func create() -> Dictionary:
	return {
		"dmg": 45.0,        # damage per body hit (head x2.6, limbs x0.55)
		"speed": 58.0,      # arrow launch speed, m/s
		"power": 0.55,      # impact 0-1: knockback and gore
		"cooldown": 0.9,    # seconds between shots
		"aimTime": 1.0,     # seconds to settle into a full aim
		"hipSpread": 0.07,  # max cone half-angle (rad) from the hip
		"aimSpread": 0.014, # ...and fully aimed
		"hipRange": 11.0,   # m before an arrow runs out of steam and dives
		"aimRange": 20.0,
		"hipDraw": 0.72,    # fraction of launch speed from a hip shot
		"aimSlow": 0.5,     # move speed multiplier while aiming
		"quiver": 30,       # arrows carried (web 20; user wants 30)
		"pickup": 1.7,      # walk-over pickup radius, m
		"shots": 1,         # arrows per release
		"pierce": 0,        # extra bodies an arrow passes through
		"explosive": false, # arrows lodge and burst after a short fuse (debug toggle until the perks stage)
	}
