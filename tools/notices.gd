## Prints the notices Godot's licence requires shipping with a build: its own licence, every
## third-party component's copyright and licence, and the full licence texts.
## Run at release: Godot --headless --path . -s tools/notices.gd > COPYRIGHT.txt
## Must not know about the game; it only reads the Engine singleton.
extends SceneTree

func _initialize() -> void:
	print(Engine.get_license_text())
	for component: Dictionary in Engine.get_copyright_info():
		print("\n== ", component["name"])
		for part: Dictionary in component["parts"]:
			print("\n".join(part["copyright"]), "\nLicense: ", part["license"])
	var licenses := Engine.get_license_info()
	for license: String in licenses:
		print("\n== ", license, "\n", licenses[license])
	quit()
