extends RefCounted

const SOURCE := "user://p09-4-fixtures/source.json"
const DESTINATION := "user://p04-contract-fixtures/migration/profile.json"
const MAP := "res://docs/p09-1-mapa-migracao.json"


static func execute(writer := Callable()) -> bool:
	if not OS.is_debug_build() or not SoulContractProfile.has_isolated_root():
		return false
	if not _no_links(SOURCE) or not _no_links(DESTINATION) or not _no_links(DESTINATION + ".bak"):
		return false
	var source := ProgressSave.read_document(SOURCE)
	if source.is_empty():
		return false
	var digest := FileAccess.get_sha256(SOURCE)
	var profile := SoulContractProfile.new()
	if not profile.open("migration"):
		return false
	if FileAccess.file_exists(DESTINATION) or FileAccess.file_exists(DESTINATION + ".bak"):
		return profile.migration.get("sha256") == digest
	var candidate := _project(source, digest)
	var validate := profile._restore.bind(false)
	if candidate.is_empty() or not validate.call(candidate) or FileAccess.get_sha256(SOURCE) != digest:
		return false
	if writer.is_valid():
		writer.call(DESTINATION, candidate.duplicate(true), validate)
	else:
		ProgressSave.store(DESTINATION, candidate, true, validate)
	var persisted := ProgressSave.read_document(DESTINATION)
	return validate.call(persisted) and persisted == JSON.parse_string(JSON.stringify(candidate))


static func _no_links(path: String) -> bool:
	var absolute := ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()
	var base := OS.get_environment("ASHEN_FIXTURE_ROOT").replace("\\", "/").simplify_path().trim_suffix("/")
	if not absolute.begins_with(base + "/"):
		return false
	while absolute != base:
		var parent := absolute.get_base_dir()
		var directory := DirAccess.open(parent)
		if directory != null and directory.is_link(absolute.get_file()):
			return false
		absolute = parent
	return true


static func _project(source: Dictionary, digest: String) -> Dictionary:
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP))
	var existing_receipt: Variant = source.get("migration", {})
	if map.get("mapa") != "ashen-souls/P09.1/2" or not existing_receipt is Dictionary or not existing_receipt.is_empty():
		return {}
	var version := ProgressSave.number(source.get("version"), ProgressSave.TEST_VERSION)
	var amount := ProgressSave.number(source.get("mastery"))
	if version < 2 or amount < 0:
		return {}
	var credits := {"saldo_PM": amount}
	var candidate: Dictionary
	match source.get("schema", ""):
		SoulContractProfile.SCHEMA:
			if not SoulContractProfile.new()._restore(source, false):
				return {}
			candidate = source.duplicate(true)
		"":
			candidate = _project_legacy(source, version, map.campos.layout_0_para_1)
		_:
			return {}
	if candidate.is_empty():
		return {}
	for row: Array in map.retiradas:
		if row[0] in candidate.acquired:
			credits[row[0]] = int(row[5])
			amount += int(row[5])
	var existing_ashes := ProgressSave.number(candidate.get("ashes", 0))
	if existing_ashes < 0:
		return {}
	candidate.ashes = existing_ashes + amount
	candidate.mastery = 0
	candidate.migration = {"version": 1, "map": map.mapa, "sha256": digest,
		"source": source.duplicate(true), "credits": credits}
	if candidate.get("legacy_slots", 0) > 0:
		var rules := []
		for pack in ShopStock.PACK_DEFINITIONS:
			rules.append(pack.draw_rules())
		candidate.migration.pack_rules = rules
	return candidate


static func _project_legacy(source: Dictionary, version: int, layout_slots: Array) -> Dictionary:
	var drawn: Variant = source.get("drawn")
	var opened: Variant = source.get("opened")
	if not drawn is Array or not opened is Array or (not source.has("rarities") and opened.size() != drawn.size()):
		return {}
	var legacy := GameSession.new()
	legacy.pack_pool = SoulRecruitment.CATALOG
	if version == ProgressSave.TEST_VERSION:
		# Valida o esquema P01 em memória, sem anexar sessão ou carregar arquivos.
		legacy._test_profile_path = SOURCE
		for species in GameSession.ENEMY_CATALOG.lightweight_pool + GameSession.ENEMY_CATALOG.planned_bosses:
			if species.bestiary_eligible:
				legacy._eligible_species[String(species.id)] = true
	if not legacy._restore_snapshot(source):
		legacy.free()
		return {}
	var bought: Array = source.bought.duplicate()
	if source.get("shop_layout", 0) == 0:
		for index in bought.size():
			bought[index] = layout_slots[int(bought[index])]
	var prepared: Array[StringName] = []
	var rarities: Array[int] = []
	var history: Dictionary = {}
	for setup in legacy._pack_contents:
		prepared.append(setup.hero_class.id)
		rarities.append(int(setup.rarity))
		var id := String(setup.hero_class.id)
		history[id] = int(history.get(id, 0)) + 1
	# A coleção legada continua íntegra no recibo, sem recontar variantes.
	var result := {
		"schema": SoulContractProfile.SCHEMA, "version": ProgressSave.VERSION,
		"cycle": legacy.run_id, "coins": legacy.shop.coins, "bought": bought,
		"acquired": source.acquired.duplicate(), "global_purchases": [], "hero_purchases": [],
		"seed": legacy.seed_value if not bought.is_empty() else 0,
		"draw_state": legacy._draw_state if not bought.is_empty() else "", "prepared": prepared,
		"legacy_slots": bought.size(), "legacy_rarities": rarities, "history": history,
		"awakened": source.get("awakened", []), "ashes": source.get("ashes", 0),
		"hero_souls": source.get("hero_souls", 0),
	}
	legacy.free()
	return result
