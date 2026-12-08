class_name Boat
extends Node3D
## Moving body of the generic catamaran. The mesh is built at load by
## boat_mesh.gd from the cockpit scene (cockpit_layout.gd), instanced under
## this node by main.gd. No downloaded hull. set_trim yaws Cockpit/Boom.
## -Z is the bow.

## Trim: boom angle (deg) from the centreline, sign by tack. 0 = in, 90 = fully out.
func set_trim(twa_deg: float, wind_from_port: bool) -> void:
	set_boom(trim_target_deg(twa_deg), wind_from_port)

## The automatic boom angle for a TWA (unchanged rule, moved here so the
## PICO-41 sheet indicator compares against the same target). NaN in, NaN out.
static func trim_target_deg(twa_deg: float) -> float:
	if not is_finite(twa_deg):
		return NAN
	return clampf(absf(twa_deg) * 0.55, 8.0, 88.0)

## Boom yaw only. A non-finite angle leaves the boom where it is.
func set_boom(out_deg: float, wind_from_port: bool) -> void:
	var boom := get_node_or_null("Cockpit/Boom") as Node3D
	if boom == null or not is_finite(out_deg):
		return
	boom.rotation_degrees.y = out_deg if wind_from_port else -out_deg
