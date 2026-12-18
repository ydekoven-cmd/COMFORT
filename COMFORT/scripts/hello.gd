extends Control

# This runs once when the scene starts.
func _ready() -> void:
	var v = Engine.get_version_info()
	var text = "Hello COMFORT!\nGodot %s.%s.%s" % [v.major, v.minor, v.patch]
	$Label.text = text
	print(text)
