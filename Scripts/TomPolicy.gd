class_name TomPolicy
extends RefCounted

static func dual_choices(effect: String, enabled: Array[bool]) -> Array[int]:
	var chosen: Array[int] = []
	if effect == "英姿":
		for index in enabled.size():
			if enabled[index]:
				chosen.append(index)
	return chosen
