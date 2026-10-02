extends StaticBody3D

## Forwards a body collision to the Possessable that owns this blocker.
## Kept as its own tiny script so HostBody only needs `has_method("body_bumped")`.

func body_bumped(_who) -> void:
	var owner_obj = get_meta("owner_obj", null)
	if owner_obj != null and is_instance_valid(owner_obj) and owner_obj.has_method("on_bumped"):
		owner_obj.on_bumped()
