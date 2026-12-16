extends "res://scripts/session/sanctuary_flow.gd"


func _initialize() -> void:
	_open_slice.call_deferred()


func _open_slice() -> void:
	var fixture := "default"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--locale="):
			root.get_node("SettingsManager").preview_locale(argument.trim_prefix("--locale="))
		elif argument == "--stock-fixture":
			fixture = "stock"
		elif argument == "--hero-mastery-fixture":
			fixture = "hero-souls"
		elif argument == "--bestiary-fixture":
			fixture = "bestiary"
		elif argument == "--relic-fixture":
			fixture = "relic-playtest"
			_near_greater = true
		elif argument == "--demon-lord-fixture":
			fixture = "stock"
			_near_demon_lord = true
		elif argument == "--migration-fixture":
			fixture = "migration"
		elif argument.begins_with("--relics="):
			_relic_override = true
			_diagnostic_relics.assign(Array(argument.trim_prefix("--relics=").split(",", false)))
	if not SoulContractProfile.Relics.valid_ids(_diagnostic_relics, 4):
		push_error(tr("P112_RELIC_INVALID"))
		quit(1)
		return
	if not _profile.open(fixture):
		push_error(tr(_profile.notice if not _profile.notice.is_empty() else "P04_INVALID_PROFILE"))
		quit(1)
		return
	if fixture == "migration" and _profile.migration.is_empty():
		push_error(tr("P094_MIGRATION_REQUIRED"))
		quit(1)
		return
	_mount_sanctuary(root)
