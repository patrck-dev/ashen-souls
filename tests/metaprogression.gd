extends "res://tests/terminal_save.gd"

const Migration := preload("res://scripts/session/metaprogression_migration.gd")
const Board := preload("res://scripts/ui/global_mastery_canvas.gd")
const JOURNEY := preload("res://tools/playtest_p03_1.gd")

var _failures := 0


func _run() -> void:
	_geometry()
	if "--geometry-only" not in OS.get_cmdline_user_args():
		_migration()
	if _failures == 0:
		print("GODOT_METAPROGRESSION_OK")
	quit(int(_failures != 0))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _geometry() -> void:
	var board := Board.new()
	board.add_child(board.board)
	board.build_layout()
	var crossings := 0
	var traversals := 0
	for index in board.edges.size():
		var edge := board.edges[index]
		var segment := board.endpoints(edge)
		for other in range(index):
			var second := board.endpoints(board.edges[other])
			var crosses := Geometry2D.segment_intersects_segment(segment[0], segment[1], second[0], second[1]) != null
			for point in segment:
				crosses = crosses or point.distance_to(Geometry2D.get_closest_point_to_segment(point, second[0], second[1])) < 0.001
			for point in second:
				crosses = crosses or point.distance_to(Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])) < 0.001
			crossings += int(crosses)
		for id in board.centers:
			if id not in edge:
				var position: Vector2 = board.centers[id]
				var nearest := Geometry2D.get_closest_point_to_segment(position, segment[0], segment[1])
				traversals += int(position.distance_to(nearest) <= Board.RADIUS)
	var mapped: Array[StringName] = []
	var centers := board.centers.values()
	for index in centers.size():
		for other in range(index):
			_check(centers[index].distance_to(centers[other]) >= Board.RADIUS * 2, "footprints de nós separados")
	for sector in Board.SECTORS:
		for node: StringName in sector:
			for id in board.stages(node):
				_check(id not in mapped, "ID visual duplicado")
				mapped.append(id)
	_check(mapped.size() == 42 and board.centers.size() == 42 and board.edges.size() == 23, "42 compras e 23 dependências reais")
	_check(crossings == 0 and traversals == 0, "geometria sem cruzamentos ou travessias")
	print("P094_GEOMETRY ", board.centers.size(), " ", board.edges.size(), " ", crossings, " ", traversals)
	board.free()


func _migration() -> void:
	if not SoulContractProfile.has_isolated_root():
		_check(false, "raiz descartável")
		return
	DirAccess.make_dir_recursive_absolute(Migration.SOURCE.get_base_dir())
	var source := _legacy(3)
	source.drawn = ["knight"]
	source.opened = [0]
	source.rarities = [0]
	source.awakened = ["knight"]
	source.hero_souls = 5
	source.ashes = 82
	var legacy_v2 := Migration._project(_legacy(2), "0".repeat(64))
	_check(not legacy_v2.is_empty() and legacy_v2.ashes == 19 and legacy_v2.legacy_rarities == [-1], "P01 v2")
	var v4 := _legacy(3)
	v4.version = 4
	v4.species_totals = {}
	v4.terminal_receipt = {}
	var from_v4 := Migration._project(v4, "1".repeat(64))
	_check(not from_v4.is_empty() and from_v4.migration.source == v4, "P01 v4 arquivado no próprio perfil")
	var p04 := SoulContractProfile.new()
	_check(p04.open("global"), "fixture do esquema de contratos")
	var existing := p04.snapshot()
	var from_p04 := Migration._project(existing, "2".repeat(64))
	_check(not from_p04.is_empty() and from_p04.legacy_slots == 0 and from_p04.ashes == existing.ashes + existing.mastery, "P04")
	var invalid := [
		{"version": 99},
		{"version": 2, "rarities": null, "opened": []},
		{"acquired": ["alien"]},
		{"acquired": ["capacity_1", "capacity_1"]},
		{"coins": 11},
	]
	for patch: Dictionary in invalid:
		var rejected := source.duplicate(true)
		rejected.merge(patch, true)
		if patch.has("rarities"):
			rejected.erase("rarities")
		ProgressSave.store(Migration.SOURCE, rejected, false)
		var bytes := FileAccess.get_sha256(Migration.SOURCE)
		_check(not Migration.execute() and not FileAccess.file_exists(Migration.DESTINATION)
			and FileAccess.get_sha256(Migration.SOURCE) == bytes, "rejeição na fronteira do escritor")
	ProgressSave.store(Migration.SOURCE, source, false)
	var digest := FileAccess.get_sha256(Migration.SOURCE)
	_fault = Fault.BEFORE_WRITE
	_check(not Migration.execute(_write_fixture) and not FileAccess.file_exists(Migration.DESTINATION), "falha antes da publicação")
	_fault = Fault.AFTER_WRITE
	_check(Migration.execute(_write_fixture), "publicação confirmada apesar de retorno ambíguo")
	var profile := SoulContractProfile.new()
	if not profile.open("migration"):
		_check(false, "reabertura do destino")
		return
	_check(profile.ashes == 191 and profile.mastery_crystals == 0 and profile.hero_souls == 5
		and profile.migration.credits.size() == 7 and profile.cycle == 9 and profile.shop.coins == 14,
		"conversão e seis compensações")
	var snapshot := profile.snapshot()
	_check(snapshot.prepared == [&"knight"] and snapshot.bought == [1, 0]
		and snapshot.draw_state == "875124" and snapshot.legacy_slots == 2 and snapshot.acquired.size() == 89,
		"direitos e reserva não sorteada")
	_check(profile.discovered(&"mage") and &"mage" not in profile.awakened_classes, "descoberta comprovada sem despertar inferido")
	var rng := RandomNumberGenerator.new()
	rng.seed = 704
	rng.state = 875124
	var bonuses: Dictionary[PackDefinition.Type, int] = {PackDefinition.Type.COMMON: 15}
	var packs: Array[PackDefinition] = [profile.shop.reservations()[1]]
	var expected := SoulRecruitment.CATALOG.draw_for_packs(704, packs, bonuses, rng)
	_check(profile.buy_upgrade(&"tower_atk_spd_2") and not profile.buy_upgrade(&"tower_hp_2"), "saldo e compra após migração")
	var bytes := FileAccess.get_sha256(Migration.DESTINATION)
	_check(Migration.execute() and FileAccess.get_sha256(Migration.DESTINATION) == bytes, "repetição neutra após compra")
	_check(profile.buy(2) and profile.prepare(999), "preparação mista")
	var team := profile.team()
	_check(team.size() == 3 and team[0].hero_class.id == &"knight" and int(team[0].rarity) == 0
		and team[1].hero_class.id == expected[0].hero_class.id and team[1].rarity == expected[0].rarity
		and team[2].hero_class.tier == 2 and team[2].rarity == HeroLoadout.Rarity.LEGACY, "legado seguido de tier fixo")
	var arena: AshenArena = JOURNEY.ARENA.instantiate()
	var run := JOURNEY.prepare(arena)
	root.add_child(arena)
	if not profile.configure_arena(arena):
		_check(false, "arena do destino")
		arena.free()
		return
	arena.combat.soul_choices = SoulChoices.new(profile.mastery, 704)
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	run.begin()
	_check(is_equal_approx(arena.tower.health.maximum, 35.0)
		and is_equal_approx(arena.tower.effective_attack_damage(), 2.0), "compatibilidade de torre")
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = profile.mastery
	root.add_child(lab)
	_check(lab.arena.tower.health.maximum == arena.tower.health.maximum and
		lab.arena.tower.effective_attack_damage() == arena.tower.effective_attack_damage(), "paridade e Lab isolado")
	lab.free()
	arena.tower.health.take_damage(arena.tower.health.current)
	_check(profile.finish(9, run, arena.combat.soul_choices) and not profile.finish(9, run, arena.combat.soul_choices)
		and profile.snapshot().legacy_slots == 0, "terminal único consome reservas")
	arena.free()
	var reload := SoulContractProfile.new()
	_check(reload.open("migration") and reload.snapshot() == profile.snapshot(), "recarga do destino")
	_check(FileAccess.get_sha256(Migration.SOURCE) == digest, "origem byte a byte")
	var file := FileAccess.open(Migration.DESTINATION, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	var recovery := SoulContractProfile.new()
	_check(recovery.open("migration") and recovery.notice == "SAVE_BACKUP_RESTORED" and Migration.execute(),
		"backup recuperado sem reaplicar crédito")
	_check(recovery.ashes == profile.ashes and recovery.migration.credits == profile.migration.credits, "recibos e saldo no backup")
