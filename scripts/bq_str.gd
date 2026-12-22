class_name BQStr
## Godot 4.7.2: String(null) is an error ("Nonexistent 'String' constructor"). obj.get("x") returns null
## when the property is missing, so every BQStr.of(obj.get("x")) goes through BQStr.of() instead.
static func of(v) -> String:
	return "" if v == null else str(v)
