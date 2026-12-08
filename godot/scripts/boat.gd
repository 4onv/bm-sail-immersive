class_name Boat
extends Node3D
## Moving body of the generic catamaran. The mesh is built at load by
## boat_mesh.gd from the cockpit scene (cockpit_layout.gd), instanced under
## this node by main.gd. No downloaded hull. set_trim yaws Cockpit/Boom.
## -Z is the bow.

## Trim: boom angle (deg) from the centreline, sign by tack. 0 = in, 90 = fully out.
func set_trim(twa_deg: float, wind_from_port: bool) -> void:
	var boom := get_node_or_null("Cockpit/Boom") as Node3D
	if boom == null:
		return
	var out := clampf(absf(twa_deg) * 0.55, 8.0, 88.0)
	boom.rotation_degrees.y = out if wind_from_port else -out
