extends SceneTree


func _initialize() -> void:
	var migrated := "--p09-4-migrate" in OS.get_cmdline_user_args() \
		and preload("res://scripts/session/metaprogression_migration.gd").execute()
	print("P09.4 ", "OK" if migrated else "REJECTED")
	quit(0 if migrated else 1)
