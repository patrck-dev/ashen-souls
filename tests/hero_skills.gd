extends SceneTree

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")

const SESSION := preload("res://scenes/session.tscn")
const STEP := 1.0 / 60.0
const ORIGIN := Vector2(550, 490)

var _game: GameSession
var _lab: HeroLab
var _combat: ArenaCombat
var _failed := false
var _capture_dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--capture-dir":
		_capture_dir = args[1]
	_game = SESSION.instantiate()
	_game.save_path = "user://hero-skills-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_check(_game.buy_offer(0), "reserva antes de abrir o Lab")
	var before := _game._snapshot()
	var save_before := FileAccess.get_file_as_string(_game.save_path)
	_game.open_hero_lab()
	_lab = _game.hero_lab
	_check(is_instance_valid(_lab), "abertura do Lab")
	if not is_instance_valid(_lab):
		quit(1)
		return
	_lab.set_paused(true)
	if "--har-02" in args:
		_test_combat_intensity()
		_lab.closed.emit()
		_check(_game.start_preparation(704) and _game.open_pack(0) and _game.launch_combat(),
			"HAR-02: iniciar partida pelo fluxo da sessão")
		if _game.arena != null and not _game.arena.combat._heroes.is_empty():
			var hero: CombatHero = _game.arena.combat._heroes[0]
			var config := hero.loadout.hero_class
			_near(hero.basic_interval(), hero.loadout.resolved_profile().nominal_basic_interval(),
				"partida aplica o intervalo resolvido")
			_near(hero.skill_cooldown(), HeroSkill.for_class(config.id).cooldown,
				"partida aplica a recarga da mesma ficha do Lab")
		else:
			_check(false, "HAR-02: herói recrutado em partida")
		if not _failed:
			print("GODOT_HAR02_OK")
		quit(int(_failed))
		return
	if "--skeleton-only" in args:
		_test_skeleton_animation()
		if not _failed:
			print("GODOT_NECROMANCER_SKELETON_OK")
		quit(int(_failed))
		return
	for config: HeroConfig in _game.pack_pool.classes:
		for rarity in 3:
			_test_basic(config, rarity)
			_test_skill(config, rarity)
			await process_frame
		print("SKILL_OK ", config.id, " × Common/Rare/Epic")
	await _test_hero_masteries()
	_test_extras()
	_test_charging_and_support()
	_test_movement_recovery()
	_test_resolver_transitions()
	_test_cleric_demo()
	await _test_necromancer_reacquires_freed_target()
	await _test_lab_controls()
	await _test_modes_and_mastery()
	if not _capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await _capture()
		await _capture_masteries()
	_lab.closed.emit()
	await process_frame
	_check(_game.hero_lab == null and _game.arena == null and not is_instance_valid(_lab),
		"limpeza na volta à loja")
	_check(_game._snapshot() == before and FileAccess.get_file_as_string(_game.save_path) == save_before,
		"save e reservas idênticos após uso do Hero Lab")
	_check(_game.start_preparation(704) and _game.open_pack(0) and _game.launch_combat(),
		"abrir pacotes e entrar em uma run depois do Lab")
	_check(_game.arena.combat._heroes[0].skill != null, "run real usa a habilidade")
	_game.queue_free()
	await process_frame
	await _test_cleric_in_run()
	if not _failed:
		print("GODOT_HERO_SKILLS_OK")
	quit(int(_failed))


func _test_cleric_demo() -> void:
	for index in _lab.classes.size():
		if _lab.classes[index].id == &"cleric":
			_lab._hero_type.select(index)
			break
	_lab.demo()
	_lab.set_paused(true)
	_combat = _lab.combat
	var cleric := _lab.selected
	_check(_combat._heroes == [cleric], "demonstração do Cleric abre sem aliados criados pelo preset")
	_combat.clear_enemies()
	cleric.health.current = cleric.health.maximum
	_ticks(610)
	var record := _lab.metrics.units[cleric.spawn_id]
	_check(record.skills == 3 and record.summons == 0 and _combat._heroes == [cleric],
		"Cleric ativa três vezes sozinho, com HP cheio, sem gerar unidades")


func _test_cleric_in_run() -> void:
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	var snapshot := {"version": ProgressSave.VERSION, "shop_layout": 1, "mastery": 0,
		"acquired": ["capacity_1", "offer_1"], "coins": 2, "bought": [2],
		"seed": 704, "drawn": ["cleric"], "opened": [0], "rarities": [0]}
	if not game._restore_snapshot(snapshot) or not game.start_preparation() or not game.launch_combat():
		_check(false, "preparar Cleric revelado em pacote Rare e iniciar run normal")
		return
	var combat := game.arena.combat
	combat.set_physics_process(false)
	combat.spawn_enabled = false
	var cleric: CombatHero = combat._heroes[0]
	var casts: Array[StringName] = []
	var added: Array[int] = []
	combat.skills.action.connect(func(_hero: CombatHero, kind: StringName) -> void: casts.append(kind))
	combat.unit_added.connect(func(unit: CombatUnit) -> void: added.append(unit.spawn_id))
	for frame in 910:
		combat.advance(STEP)
	_check(casts == [&"skill", &"skill", &"skill"] and added.is_empty() and combat._heroes == [cleric],
		"três bênçãos na run normal não criam nenhuma unidade")
	_check(cleric.statuses.has(&"blessing") and is_equal_approx(cleric.effective_attack(),
		cleric.loadout.attack_damage * 1.15), "Divine Blessing aplica o buff na run normal")
	if not _capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(_capture_dir.path_join("cleric-run.png")) == OK,
			"captura de Divine Blessing na run normal")
	game.queue_free()


func _test_combat_intensity() -> void:
	var skill_seconds := {
		&"knight": 5.0, &"archer": 5.0, &"mage": 6.0, &"assassin": 4.0,
		&"guardian": 6.0, &"barbarian": 6.0, &"cleric": 5.0, &"firemage": 6.0,
		&"bard": 8.0, &"paladin": 6.0, &"lancer": 5.0, &"druid": 6.0,
		&"necromancer": 5.0, &"alchemist": 7.0,
	}
	var expanded := {&"paladin": 3, &"lancer": 3, &"cleric": 4,
		&"firemage": 4, &"druid": 4, &"alchemist": 4}
	for config: HeroConfig in _game.pack_pool.classes:
		_reset()
		var hero := _hero(config.id, ORIGIN)
		var target := _enemy(ORIGIN + Vector2(28, 0))
		var basic_seconds := 1.2 if config.attack == HeroConfig.Attack.MELEE or config.id == &"archer" else 1.6
		var class_frequency := 1.1 if config.id in [&"assassin", &"druid"] else 1.0
		_near(config.attack_interval, basic_seconds, "%s intervalo-base" % config.id)
		_near(hero.skill_cooldown(), skill_seconds[config.id], "%s cooldown-base" % config.id)
		var lab_setup := _lab._loadout(config)
		_near(lab_setup.attack_interval, hero.loadout.attack_interval, "%s básico no Lab" % config.id)
		_near(lab_setup.effective_skill.cooldown, hero.skill.cooldown, "%s skill no Lab" % config.id)
		if expanded.has(config.id):
			for offset in range(30, 37):
				_enemy(ORIGIN + Vector2(offset, 0))
		var basics: Array[float] = []
		var specials: Array[float] = []
		var hits: Dictionary[int, int] = {}
		_combat.skills.action.connect(func(source: CombatHero, kind: StringName) -> void:
			if source == hero and kind in [&"attack", &"skill"]:
				var starts := basics if kind == &"attack" else specials
				starts.append(_combat.elapsed_seconds)
		)
		_combat.skills.hit.connect(func(source: int, unit: CombatTarget, kind: StringName, _amount: float) -> void:
			if source == hero.spawn_id and kind == &"basic_damage":
				hits[unit.spawn_id] = hits.get(unit.spawn_id, 0) + 1
		)
		_combat.skill_enabled = false
		_combat.hero_ai = true
		var saw_basic_vfx := false
		for tick in 160:
			_ticks(1)
			saw_basic_vfx = saw_basic_vfx or not _combat.visuals.action_visuals._active.is_empty()
			if basics.size() == 2:
				break
		_check(basics.size() == 2, "%s reinicia o básico" % config.id)
		if basics.size() == 2:
			_check(absf(basics[1] - basics[0] - basic_seconds / class_frequency) <= STEP + 0.0001,
				"%s cadência real de básicos" % config.id)
		_combat.basic_enabled = false
		_ticks(40)
		if not hero.basic.effects.is_empty():
			_check(saw_basic_vfx, "%s emite VFX nas novas cadências" % config.id)
		var expected_strikes := 4 if config.id == &"assassin" else 2
		_near(hits.get(target.spawn_id, 0), expected_strikes, "%s hits por alvo em dois básicos" % config.id)
		var damage := hero.basic.flat_damage + hero.effective_attack() * hero.basic.damage
		_near(target.current_hp(), 200.0 - damage * expected_strikes, "%s dano acumulado dos básicos" % config.id)
		if expanded.has(config.id):
			_near(hits.size(), expanded[config.id], "%s total de alvos do básico" % config.id)
			for count: int in hits.values():
				_near(count, 2, "%s um hit por alvo por básico" % config.id)
		_combat.skill_enabled = true
		for tick in 900:
			_ticks(1)
			if specials.size() == 2:
				break
		_check(specials.size() == 2, "%s recarrega a especial" % config.id)
		if specials.size() == 2:
			_near(specials[1] - specials[0], skill_seconds[config.id], "%s cadência real de especiais" % config.id)
	_reset()
	var archer := _hero(&"archer", ORIGIN)
	var target := _enemy(ORIGIN + Vector2(28, 0))
	_check(_combat.skills.basic_attack(archer, _combat, target), "iniciar básico para verificar relógios")
	archer.special_remaining = archer.skill_cooldown()
	archer.set_status(&"anthem", SkillStatus.new(1.0, 102, 0.25))
	archer.advance_action_clock(0.2)
	_near(archer._cooldown, 0.95, "ATK SPD só acelera básico")
	_near(archer.special_remaining, 4.8, "ATK SPD preserva relógio especial")
	var charge := archer.skill_charge()
	archer.set_skill_cdr(0.25)
	_near(archer.skill_charge(), charge, "CDR conserva carga relativa")
	_near(archer.skill_cooldown(), 5.0 * 0.75, "CDR aplicado à recarga-base")
	_near(archer._cooldown, 0.95, "CDR preserva relógio básico")
	_test_movement_recovery()


func _test_basic(config: HeroConfig, rarity: int) -> void:
	_reset()
	var hero := _hero(config.id, ORIGIN, rarity)
	var enemy := _enemy(ORIGIN + Vector2(30, 0))
	var support := _enemy(ORIGIN + Vector2(36, 0))
	var basic := hero.basic
	for offset in range(37, 45):
		_enemy(ORIGIN + Vector2(offset, 0))
	var prefix := "%s/%d básico" % [config.id, rarity]
	_combat.hero_ai = true
	_combat.advance(STEP)
	_combat.hero_ai = false
	var record := _lab.metrics.units[hero.spawn_id]
	_check(record.attacks == 1 and record.skills == 0, prefix + " durante carregamento")
	_near(hero.movement_recovery_remaining, 0.5, prefix + " recuperação após básico")
	_near(hero.special_remaining, hero.skill_cooldown() - STEP, prefix + " preserva carga")
	_near(hero._cooldown, hero.loadout.attack_interval, prefix + " cadência")
	_ticks(40)
	_near(enemy.current_hp(), 200 - hero.effective_attack() * basic.damage, prefix + " dano principal")
	_check(record.basic_damage > 0.0 and record.skill_damage == 0.0, prefix + " métrica")
	var expected_hits := basic.limit + 1 if config.id == &"firemage" else basic.limit
	_near(record.hits, expected_hits, prefix + " limite de alvos")
	if basic.action == HeroSkill.Action.LINE or config.id == &"firemage":
		_near(support.current_hp(), 200 - hero.effective_attack() * basic.secondary, prefix + " dano secundário")
	if config.id == &"alchemist":
		_check(_combat.skills.persistent_areas.active.is_empty(), prefix + " frasco sem poça")


func _test_charging_and_support() -> void:
	_reset()
	var knight := _hero(&"knight", ORIGIN)
	var cleric := _hero(&"cleric", ORIGIN + Vector2(0, 25))
	var other := _hero(&"cleric", ORIGIN + Vector2(0, -25))
	var bard := _hero(&"bard", ORIGIN + Vector2(-30, 0))
	var paladin := _hero(&"paladin", ORIGIN + Vector2(30, 0))
	var necromancer := _hero(&"necromancer", ORIGIN + Vector2(0, 50))
	knight.health.current *= 0.5
	bard.health.current *= 0.5
	_combat.hero_ai = true
	_combat.basic_enabled = false
	_ticks(301)
	_check(knight.skill_charge() == 1.0 and _lab.metrics.units[knight.spawn_id].skills == 0, "ofensiva aguarda alvo")
	_check(_lab.metrics.units[cleric.spawn_id].skills == 1 and _lab.metrics.units[other.spawn_id].skills == 1,
		"Clerics ativam sem inimigos")
	_near(knight.health.current, knight.health.maximum * 0.80, "cura coletiva do Cleric")
	_near(bard.health.current, bard.health.maximum * 0.80, "cura múltiplos aliados")
	_near(knight.effective_attack(), knight.loadout.attack_damage * 1.15, "bênçãos idênticas não somam")
	_check(_lab.metrics.units[necromancer.spawn_id].summons == 1, "invoca sem inimigos")
	_ticks(76)
	_check(paladin.health.shield > 0.0 and knight.health.shield > 0.0, "Paladin protege sem inimigos")
	bard.relocate(knight.global_position + Vector2(-30, 0))
	bard.special_remaining = 0.0
	_ticks(16)
	_near(knight.attack_rate_multiplier(), 1.25, "cadência do Bard sem inimigos")
	_near(knight.effective_attack(), knight.loadout.attack_damage * 1.15, "buffs coexistem")
	var charge := cleric.skill_charge()
	for index in _lab.classes.size():
		if _lab.classes[index].id == &"cleric":
			_lab._hero_type.select(index)
			break
	_lab._set_cdr(25)
	_near(cleric.skill_cooldown(), 3.75, "CDR máximo")
	_near(cleric.skill_charge(), charge, "CDR preserva percentual de carga")
	_near(other.skill_cooldown(), 3.75, "CDR compartilhado pela classe")
	_near(knight.skill_cooldown(), 5.0, "CDR não afeta outra classe")
	_lab._set_cdr(0)
	var enemy := _enemy(knight.global_position + Vector2(30, 0))
	_ticks(24)
	_check(_lab.metrics.units[knight.spawn_id].skills == 1 and enemy.current_hp() < 200,
		"skill carregada executa mesmo com básicos desligados")


func _test_skill(config: HeroConfig, rarity: int) -> void:
	_reset()
	var hero := _hero(config.id, ORIGIN, rarity)
	var skill := hero.skill
	var atk := hero.effective_attack()
	var prefix := "%s/%d" % [config.id, rarity]
	_check(hero.health.maximum == HeroConfig.TIER_HP[config.tier - 1] + config.hp_points + rarity, prefix + " HP")
	_check(atk == HeroConfig.TIER_ATK[config.tier - 1] + config.attack_points + rarity, prefix + " ATK")
	var distance := 30.0
	if skill.action == HeroSkill.Action.LINE:
		distance = 42.0
	var enemy := _enemy(ORIGIN + Vector2(distance, 0))
	var others: Array[LightweightEnemy] = []
	var ally := _hero(&"knight", ORIGIN + Vector2(0, -26), rarity)
	ally.health.current *= 0.2
	var expected_heal := ally.health.maximum * 0.15
	var ally_hp := ally.health.current
	if skill.action in [HeroSkill.Action.CONE, HeroSkill.Action.CIRCLE, HeroSkill.Action.LINE,
			HeroSkill.Action.JUDGMENT, HeroSkill.Action.GRASP, HeroSkill.Action.FLASK] or config.id == &"firemage":
		for index in 10:
			var offset := Vector2(distance + index * 0.8 + 1, -3.0 if index % 2 == 0 else 5.0)
			others.append(_enemy(ORIGIN + offset))
	_near(hero.skill_charge(), 0.0, prefix + " carga inicial")
	_combat.hero_ai = true
	hero._patrol_remaining = 10.0
	hero._patrol_destination = ORIGIN
	ally._cooldown = 100.0
	hero.special_remaining = 0.0
	_combat.advance(0.0)
	_combat.hero_ai = false
	var record := _lab.metrics.units[hero.spawn_id]
	_check(record.skills == 1, prefix + " habilidade automática")
	_near(hero.special_remaining, skill.cooldown, prefix + " recarga independente")
	_near(hero._cooldown, 0.0, prefix + " ataque básico não coincide")
	if hero.time_to_action_hit() > 0.0:
		_near(hero.movement_recovery_remaining, 0.0, prefix + " recuperação aguarda a aplicação")
		_combat.advance(hero.time_to_action_hit())
	_near(hero.movement_recovery_remaining, 0.0 if skill.execution_duration > 0.0 else 0.5,
		prefix + " recuperação após especial")
	match skill.action:
		HeroSkill.Action.SINGLE:
			_near(enemy.current_hp(), 200 - atk, prefix + " corte")
		HeroSkill.Action.MISSILE:
			_near(enemy.current_hp(), 200, prefix + " sem dano antes do impacto")
			_ticks(40)
			_near(enemy.current_hp(), 200 - atk * skill.damage, prefix + " projétil")

			if config.id == &"firemage":
				_near(others[0].current_hp(), 200 - atk * 0.6, prefix + " explosão secundária")
				_near(record.hits, 6, prefix + " limite da explosão")
		HeroSkill.Action.CONE, HeroSkill.Action.CIRCLE, HeroSkill.Action.LINE, HeroSkill.Action.RECTANGLE:
			_near(enemy.current_hp(), 200 - atk * skill.damage * skill.initial_damage_scale,
				prefix + " dano inicial da área")
		HeroSkill.Action.TARGET_AREA:
			var initial := atk * skill.damage * skill.initial_damage_scale
			var multiplier := skill.damage * skill.pulse_attack_scale if skill.pulse_attack_scale > 0.0 				else skill.secondary * skill.pulse_secondary_scale
			_near(enemy.current_hp(), 200 - initial, prefix + " dano inicial centrado no alvo")
			_ticks(30)
			_near(enemy.current_hp(), 200 - initial - atk * multiplier, prefix + " primeiro pulso")
		HeroSkill.Action.HEAL:
			_near(ally.health.current, ally_hp + expected_heal, prefix + " cura efetiva")
			_near(record.healing, expected_heal, prefix + " métrica de cura")
			_near(ally.effective_attack(), ally.loadout.attack_damage * 1.15, prefix + " buff coletivo")
		HeroSkill.Action.ANTHEM:
			_near(ally.attack_rate_multiplier(), 1.25, prefix + " ATK SPD")
			_near(ally.effective_attack(), ally.loadout.attack_damage, prefix + " ATK preservado")
			_check(_combat.skills.cast(hero, _combat, true), prefix + " renovar buff")
			_combat.advance(hero.time_to_action_hit())
			_near(ally.attack_rate_multiplier(), 1.25, prefix + " sem acúmulo")
			_ticks(300)
			_near(ally.attack_rate_multiplier(), 1.0, prefix + " expiração do buff")
		HeroSkill.Action.JUDGMENT:
			_near(record.hits, 0, prefix + " escudo exclusivamente defensivo")
			_near(enemy.current_hp(), 200, prefix + " HP inimigo preservado")
			var shield := ally.health.maximum * 0.2
			_near(ally.health.shield, shield, prefix + " escudo percentual")
			_check(_combat.skills.cast(hero, _combat, true), prefix + " renovar escudo")
			_combat.advance(hero.time_to_action_hit())
			_near(ally.health.shield, shield, prefix + " sem acúmulo de escudo")
			ally.health.take_damage(shield * 0.5)
			_near(ally.health.current, ally_hp, prefix + " escudo absorve antes do HP")
			_near(record.absorbed, shield * 0.5, prefix + " métrica de absorção")
			_ticks(240)
			_near(ally.health.shield, 0.0, prefix + " expiração de escudo")
		HeroSkill.Action.GRASP:
			_near(enemy.current_hp(), 200 - atk * 0.5, prefix + " impacto")
			var areas := _combat.skills.persistent_areas.active
			_check(areas.size() == 4 and areas[0].has_started() and not areas[1].has_started(),
				prefix + " quatro círculos com início escalonado")
			_ticks(15)
			_near(enemy.current_hp(), 200 - atk, prefix + " pulso do primeiro círculo")
			_ticks(15)
			_near(enemy.current_hp(), 200 - atk * 1.5, prefix + " segundo pulso do primeiro círculo")
		HeroSkill.Action.SUMMON:
			var summon: CombatHero = _combat._heroes.back()
			_near(summon.health.maximum, hero.health.maximum * 0.4, prefix + " HP da invocação")
			_near(summon.loadout.attack_damage, atk * 0.5, prefix + " ATK da invocação")
			_check(_combat.skills.cast(hero, _combat, true) and not _combat.skills.cast(hero, _combat, true),
				prefix + " limite de duas invocações")
			_ticks(720)
			_check(_combat._heroes.size() == 2, prefix + " expiração das invocações")
			_combat.skills.cast(hero, _combat, true)
			hero.health.take_damage(hero.health.maximum)
			_check(_combat._heroes == [ally], prefix + " limpeza imediata na morte")
		HeroSkill.Action.FLASK:
			_ticks(25)
			_near(enemy.current_hp(), 200 - atk * 0.75, prefix + " impacto do frasco")
			_near(record.hits, 8, prefix + " limite inicial corrosivo")
			enemy.take_damage(2.0)
			_near(enemy.current_hp(), 200 - atk * 0.75 - 2.0, prefix + " dano externo integral")
			_ticks(60)
			_near(enemy.current_hp(), 200 - atk * 1.10 - 2.0, prefix + " primeiro tick corrosivo")
			enemy.global_position += Vector2(100, 0)
			_ticks(60)
			_near(enemy.current_hp(), 200 - atk * 1.10 - 2.0, prefix + " sem veneno residual")


func _test_extras() -> void:
	_reset()
	var assassin := _hero(&"assassin", ORIGIN)
	var target := _enemy(ORIGIN + Vector2(-30, 0))
	_combat.skills.cast(assassin, _combat, true)
	_combat.remove_hero(assassin)
	_ticks(20)
	_near(target.current_hp(), 200, "morte cancela os pulsos pendentes")
	var mage := _hero(&"mage", ORIGIN)
	_combat.skills.cast(mage, _combat, true)
	_combat.advance(mage.time_to_action_hit())
	_combat.remove_hero(mage)
	_ticks(30)
	_near(target.current_hp(), 200, "morte do Mage encerra o projétil")
	var archer := _hero(&"archer", ORIGIN)
	_combat.skills.cast(archer, _combat, true)
	_combat.advance(archer.time_to_action_hit())
	target.take_damage(999.0)
	_ticks(30)
	for flight: CombatProjectile in _combat.projectiles_layer.get_children():
		_check(not flight._active, "projétil cancela de modo seguro ao invalidar alvo")

	_reset()
	var lancer := _hero(&"lancer", ORIGIN)
	var front := _enemy(ORIGIN + Vector2(0, -40))
	var side := _enemy(ORIGIN + Vector2(27, -45))
	var outside := _enemy(ORIGIN + Vector2(28, -48))
	var behind := _enemy(ORIGIN + Vector2(0, 65))
	_combat.skills.cast(lancer, _combat, true)
	_combat.advance(lancer.time_to_action_hit())
	_check(front.current_hp() < 200 and side.current_hp() < 200 and outside.current_hp() == 200
		and behind.current_hp() == 200, "Lancer vertical respeita largura e direção")
	var normal_position := ORIGIN + Vector2(165, -68)
	var normal := _enemy(normal_position)
	var basher := _hero(&"guardian", normal_position - Vector2(34, 0))
	_combat.skills.cast(basher, _combat, true)
	_combat.advance(basher.time_to_action_hit())
	_near(normal.global_position.x, normal_position.x, "Shield Bash conserva a posicao do alvo")
	var boss := _combat.add_boss(ORIGIN + Vector2(60, -65))
	var boss_position := boss.global_position
	var guardian := _hero(&"guardian", boss_position - Vector2(32, 0))
	_combat.skills.cast(guardian, _combat, true)
	var druid := _hero(&"druid", ORIGIN)
	_combat.skills.cast(druid, _combat, true)
	_combat.advance(guardian.time_to_action_hit())
	_check(boss.global_position == boss_position,
		"boss imune a knockback e imobilização")

	_reset()
	var first := _hero(&"alchemist", ORIGIN)
	var second := _hero(&"alchemist", ORIGIN + Vector2(0, 22))
	var foe := _enemy(ORIGIN + Vector2(80, 0))
	_check(_combat.skills.cast(first, _combat, true), "primeira poça")
	_ticks(13)
	_check(_combat.skills.cast(second, _combat, true), "segunda poça defasada")
	_ticks(105 + ceili(second.loadout.hero_class.animation.skill_apply_delay() / STEP))
	var total_periodic: float = _lab.metrics.units[first.spawn_id].periodic + _lab.metrics.units[second.spawn_id].periodic
	_near(total_periodic, (first.effective_attack() + second.effective_attack()) * 0.35, "pulsos independentes em sobreposicao")
	_ticks(320)
	_check(_combat.skills.persistent_areas.active.is_empty(), "poças limpas após duração")


func _test_skeleton_animation() -> void:
	_reset()
	var necromancer := _hero(&"necromancer", ORIGIN)
	_check(_combat.skills.cast(necromancer, _combat, true), "Raise the Dead inicia o portal")
	_ticks(25)
	_check(_combat._heroes.size() == 2, "Raise the Dead materializa um esqueleto")
	if _combat._heroes.size() != 2:
		return
	var skeleton := _combat._heroes.back() as CombatHero
	_check(skeleton.summoner_id == necromancer.spawn_id and skeleton.loadout.hero_class == HeroSkills.SKELETON,
		"Raise the Dead usa a mesma unidade com dono próprio")
	var animation := skeleton.animation_player
	_check(animation.pose == HeroAnimation.Pose.IDLE, "esqueleto começa em idle")
	animation.advance_locomotion(skeleton.movement_speed() / animation.profile.run_fps, skeleton.movement_speed(), false)
	_check(animation.pose == HeroAnimation.Pose.RUN and animation.frame_index == 1, "sprite de corrida")
	var target := _enemy(skeleton.global_position + Vector2(-23, 0))
	_check(_combat.skills.basic_attack(skeleton, _combat, target, true), "esqueleto tem ataque melee em alcance")
	_check(skeleton.sprite.flip_h, "esqueleto vira para o alvo à esquerda")
	for frame in 4:
		_check(animation.pose == HeroAnimation.Pose.SKILL and animation.frame_index == frame,
			"frame de ataque %s" % frame)
		_near(target.current_hp(), 200.0 if frame < 2 else 200.0 - skeleton.effective_attack(),
			"dano único no frame 2")
		_ticks(5)
	skeleton.health.take_damage(0.1)
	_check(animation.pose == HeroAnimation.Pose.HIT, "pose de hit")
	skeleton.health.take_damage(1000.0)
	_check(not skeleton.is_targetable() and not _combat._heroes.has(skeleton), "morte invalida a unidade imediatamente")
	var corpse := _combat.death_effects.get_child(-1) as Sprite2D
	_check(corpse != null, "representação visual da morte")
	if corpse != null:
		_ticks(1)
		_check(corpse.texture == animation.profile.frame_texture(HeroAnimation.Pose.FAINT, 0), "primeiro frame de morte")
		_ticks(6)
		_check(corpse.texture == animation.profile.frame_texture(HeroAnimation.Pose.FAINT, 1), "segundo frame de morte")
		_ticks(6)
		_check(corpse.is_queued_for_deletion(), "morte executa uma vez")


func _test_necromancer_reacquires_freed_target() -> void:
	for remove_group: bool in [false, true]:
		_reset()
		var necromancer := _hero(&"necromancer", ORIGIN)
		var target := _enemy(ORIGIN + Vector2(35, 0))
		_combat.hero_ai = true
		_ticks(1)
		_check(_combat.skills.cast(necromancer, _combat, true), "invocar antes de remover o alvo")
		var skeleton: CombatHero = _combat._heroes.back()
		_ticks(1)
		_check(necromancer._target == target and skeleton._target == target,
			"Necromancer e esqueleto compartilham o alvo")
		if remove_group:
			_combat.clear_enemies()
		else:
			target.take_damage(target.stats.max_hp)
		await process_frame
		_check(not is_instance_valid(target), "o alvo foi liberado antes do próximo passo")
		_ticks(1)
		_check(necromancer.state == CombatHero.State.RECOVERY and skeleton.state == CombatHero.State.RECOVERY,
			"Necromancer e esqueleto aguardam recuperação após a remoção")
		var replacement := _enemy(ORIGIN + Vector2(65, 0))
		_ticks(30)
		_check(necromancer._target == replacement and skeleton._target == replacement,
			"Necromancer e esqueleto adquirem um novo alvo")


func _test_movement_recovery() -> void:
	_reset()
	var archer := _hero(&"archer", ORIGIN)
	var target := _enemy(ORIGIN + Vector2(150, 0))
	_combat.hero_ai = true
	archer.velocity = Vector2(50, 0)
	_combat.advance(0.0)
	_check(archer.velocity == Vector2.ZERO and archer.global_position == ORIGIN, "arqueiro para ao lançar")
	_near(archer.movement_recovery_remaining, 0.5, "recuperação começa com projétil em voo")
	_near(target.current_hp(), 200.0, "recuperação independe do impacto")
	target.global_position += Vector2(120, 0)
	var flipped := archer.sprite.flip_h
	_ticks(29)
	_check(archer.global_position == ORIGIN and archer.sprite.flip_h == flipped, "recuperação preserva posição e orientação")
	_near(archer._cooldown, archer.loadout.attack_interval - 29 * STEP, "cadência continua durante recuperação")
	_ticks(2)
	_check(archer.global_position.x > ORIGIN.x, "ranged retoma a perseguição após a recuperação")

	_reset()
	var assassin := _hero(&"assassin", ORIGIN)
	var victim := _enemy(ORIGIN + Vector2(30, 0))
	_combat.hero_ai = true
	_check(_combat.skills.cast(assassin, _combat, true), "iniciar Shadow Combo")
	_near(assassin.movement_recovery_remaining, 0.0, "Shadow Combo aguarda o último golpe")
	_ticks(7)
	_check(assassin.global_position == ORIGIN and assassin.action_hidden, "Assassin imóvel durante a sequência")
	_ticks(48)
	_near(assassin.movement_recovery_remaining, 0.5, "recuperação começa após o último golpe")
	_ticks(7)
	_check(_combat.skills.basic_attack(assassin, _combat, victim), "básico válido durante recuperação")
	_combat.advance(assassin.action_execution.end_time)
	_near(assassin.movement_recovery_remaining, 0.5, "ação consecutiva renova recuperação")
	var skill_remaining := assassin.special_remaining
	var attack_remaining := assassin._cooldown
	var destination := ORIGIN + Vector2(-80, -58)
	_check(_combat.try_reposition(assassin, destination) == ArenaCombat.Drop.READY, "drop manual durante recuperação")
	_near(assassin.special_remaining, skill_remaining, "drop preserva recarga da habilidade")
	_near(assassin._cooldown, attack_remaining, "drop preserva intervalo básico")
	_ticks(29)
	_check(assassin.global_position == destination, "drop não libera locomoção autônoma")

	_reset()
	assassin = _hero(&"assassin", ORIGIN)
	_check(not _combat.skills.cast(assassin, _combat, true), "cast sem alvo é inválido")
	_near(assassin.movement_recovery_remaining, 0.0, "tentativa inválida não bloqueia movimento")
	victim = _enemy(ORIGIN + Vector2(30, 0))
	_check(_combat.skills.cast(assassin, _combat, true), "Shadow Combo antes de perder alvo")
	victim.take_damage(victim.current_hp())
	_combat.hero_ai = true
	_ticks(55)
	_check(assassin.action_execution == null and assassin.global_position == ORIGIN, "sequência termina no local original")
	_near(assassin.movement_recovery_remaining, 0.5, "sequência cancelada entra em recuperação")
	_ticks(31)
	_check(assassin.state == CombatHero.State.PATROL, "retoma a patrulha após cancelamento")


func _test_resolver_transitions() -> void:
	_reset()
	var archer := _hero(&"archer", ORIGIN)
	var target := _enemy(ORIGIN + Vector2(115, 0))
	var base := archer.loadout.attack_damage
	archer.set_status(&"blessing", SkillStatus.new(1.0, 101, 0.15))
	archer.set_status(&"anthem", SkillStatus.new(0.2, 102, 0.25))
	_check(_combat.skills.basic_attack(archer, _combat, target, true), "disparo para validar snapshot")
	var interval := archer._cooldown
	archer.special_remaining = archer.skill_cooldown()
	archer.advance_action_clock(0.1)
	_near(archer._cooldown, interval - 0.125, "Anthem acelera o relógio atual do básico")
	var skill_remaining := archer.special_remaining
	_combat.skills.advance_unit(archer, 0.2)
	archer.remove_status(&"blessing")
	_near(archer.effective_attack(), base, "expiração de Blessing restaura só o ATK atual")
	archer.advance_action_clock(0.1)
	_near(archer._cooldown, interval - 0.225, "fim do Anthem preserva restante e ritmo normal")
	_near(archer.special_remaining, skill_remaining - 0.1, "Skill CDR independente durante troca de ritmo")
	var charge := archer.skill_charge()
	archer.set_skill_cdr(0.9)
	_near(archer.skill_charge(), charge, "alteração de CDR conserva carga proporcional")
	_near(archer._cooldown, interval - 0.225, "alteração de CDR não mexe no relógio básico")
	_combat.advance(0.5)
	_near(target.current_hp(), 200.0 - base * 1.15, "projétil mantém ATK do disparo")

	_reset()
	var alchemist := _hero(&"alchemist", ORIGIN)
	_enemy(ORIGIN + Vector2(70, 0))
	alchemist.set_status(&"blessing", SkillStatus.new(1.0, 104, 0.15))
	var area_attack := alchemist.effective_attack()
	_check(_combat.skills.cast(alchemist, _combat, true), "cast de área para validar potência capturada")
	alchemist.remove_status(&"blessing")
	_ticks(60)
	var areas := _combat.skills.persistent_areas.active
	_check(areas.size() == 1, "área criada após remoção da bênção")
	if areas.size() == 1:
		_near(areas[0].pulse_damage, area_attack * alchemist.skill.secondary, "área retém ATK do cast")

	_reset()
	var assassin := _hero(&"assassin", ORIGIN)
	var victim := _enemy(ORIGIN + Vector2(28, 0))
	assassin.set_status(&"blessing", SkillStatus.new(1.0, 105, 0.15))
	var pulse_damage := assassin.effective_attack() * assassin.skill.damage * assassin.skill.pulse_attack_scale
	_check(_combat.skills.cast(assassin, _combat, true), "Shadow Combo com bênção")
	assassin.remove_status(&"blessing")
	_ticks(60)
	_near(victim.current_hp(), 200.0 - pulse_damage * 3.0, "pulsos conservam a potência inicial")

	var progress := MasteryProgress.new(GameSession.MASTERY_CATALOG)
	_check(progress.restore_acquired([&"tower_hp", &"tower_atk_spd", &"heroes_hp"]), "fixture de reconstrução")
	var tower := _lab.arena.tower
	_check(progress.apply_tower(tower, true), "torre aplica atributos iniciais")
	tower.health.take_damage(5.0)
	var wounded := tower.health.current
	_check(progress.apply_tower(tower, true), "torre reaplica a referência")
	_near(tower.health.current, wounded, "recalcular torre não cura")
	_near(tower.health.maximum, 35.0, "recalcular torre não acumula HP")
	_near(tower.attack_interval, 2.0 / 1.10, "recalcular torre não acumula frequência")
	var rebuilt := progress.effective_hero(progress.effective_hero(assassin.loadout))
	_near(rebuilt.max_hp, assassin.loadout.max_hp + 1.0, "reconstruir ficha não reaplica a compra")
	_near(assassin.health.current, assassin.loadout.max_hp, "reconstrução não altera entidade existente")
	var invalid := HeroLoadout.new()
	invalid.hero_class = assassin.loadout.hero_class.duplicate() as HeroConfig
	invalid.hero_class.projectile_speed = NAN
	var count := _combat._heroes.size()
	_check(_combat.add_hero(invalid, ORIGIN) == null and _combat._heroes.size() == count,
		"ficha inválida não publica entidade parcial")


func _test_lab_controls() -> void:
	_reset()
	var hero := _hero(&"knight", ORIGIN)
	_enemy(ORIGIN + Vector2(30, 0))
	_combat.hero_ai = true
	_lab._speed.select(4)
	_lab._physics_process(STEP)
	_near(_combat.elapsed_seconds, 0.0, "pausa segura a simulação")
	_lab._frame()
	_lab._physics_process(STEP)
	_near(_combat.elapsed_seconds, STEP, "avanço de um passo fixo")
	_near(hero.movement_recovery_remaining, 0.5, "passo isolado inicia recuperação")
	_lab._physics_process(STEP)
	_near(hero.movement_recovery_remaining, 0.5, "pausa congela recuperação já iniciada")
	_lab.set_paused(false)
	_lab._physics_process(STEP)
	_near(_combat.elapsed_seconds, STEP * 5, "4× executa quatro passos")
	_near(hero.movement_recovery_remaining, 0.5 - STEP * 4, "4× acelera a recuperação pela simulação")
	_lab._speed.select(0)
	for index in 4:
		_lab._physics_process(STEP)
	_near(_combat.elapsed_seconds, STEP * 6, "0,25× executa um passo a cada quatro")
	_near(hero.movement_recovery_remaining, 0.5 - STEP * 5, "0,25× desacelera a recuperação")
	_lab.set_paused(true)
	var destination := ORIGIN + Vector2(-80, -58)
	_check(_combat.try_reposition(hero, destination) == ArenaCombat.Drop.READY and hero.global_position == destination,
		"reposicionamento no Lab usa o validador da arena")
	var previous := _lab.arena
	_lab.reset()
	await process_frame
	_check(not is_instance_valid(previous), "reset remove a arena e os nós de combate anteriores")


func _test_modes_and_mastery() -> void:
	_reset()
	_lab._mode.select(1)
	_lab._mode_changed(1)
	_combat = _lab.combat
	_lab._hero_count.value = 2
	_lab._add_heroes()
	_check(_combat._heroes.size() == 2 and
		_combat._heroes[0].loadout.hero_class == _combat._heroes[1].loadout.hero_class, "duplicatas no Sandbox")
	var hero: CombatHero = _combat._heroes[0]
	var config := hero.loadout.hero_class
	_check(_lab.mastery.restore_acquired([&"capacity_1", &"heroes_reach", &"heroes_atk",
		&"heroes_move", &"heroes_projectile_speed", &"heroes_hp"]), "perfil de maestria isolado para teste")
	var base_atk := hero.effective_attack()
	var base_hp := hero.health.maximum
	_lab._mastery.button_pressed = true
	_combat = _lab.combat
	hero = _combat._heroes[0]
	_near(hero.effective_attack(), base_atk + _lab.mastery.effect(MasteryUpgrade.Effect.HERO_ATK), "maestria de ataque")
	_near(hero.health.maximum, base_hp + _lab.mastery.effect(MasteryUpgrade.Effect.HERO_HP), "maestria de vida")
	var expected_reach := config.attack_reach * (1.0 + config.percent_per_point * (
		config.reach_points + _lab.mastery.effect(MasteryUpgrade.Effect.HERO_REACH)))
	_near(hero.effective_reach(), expected_reach, "maestria de alcance")
	_lab._mastery.button_pressed = false
	_combat = _lab.combat
	hero = _combat._heroes[0]
	_near(hero.effective_attack(), base_atk, "retirar maestria devolve atributos")
	_lab._enemy_count.value = 6
	for shape in 6:
		_lab._formation.select(shape)
		_lab._add_enemies()
		_check(_combat.lightweight_enemies.count() == 6, "formação de debug %d" % shape)
		_combat.clear_enemies()
		await process_frame
	_lab._survival()
	_lab.set_paused(true)
	_combat = _lab.combat
	_check(_combat.lab_survival and _combat._heroes.size() == 2 and _combat.tower_attack,
		"Survival reutiliza formação e torre")
	_ticks(150)
	_check(_combat.lightweight_enemies.count() > 0, "Survival usa ondas reais")
	_lab._export()
	_check(_lab._notice.text.begins_with("Relatório salvo em "), "exportação de métricas local")
	var report_path := _lab._notice.text.trim_prefix("Relatório salvo em ")
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	_check(report is Dictionary and report.has("units") and report.has("classes") and report.has("events"),
		"relatório inclui unidades, classes e log")
	_lab._mode.select(0)
	_lab._continuous.set_pressed_no_signal(false)
	_lab._tower_attack.set_pressed_no_signal(false)
	_lab._tower_safe.set_pressed_no_signal(true)


func _capture() -> void:
	_lab._speed.select(2)
	for id: StringName in [&"lancer", &"bard", &"druid", &"alchemist", &"necromancer", &"firemage",
			&"knight", &"mage", &"archer", &"assassin", &"guardian", &"barbarian", &"cleric", &"paladin"]:
		for index in _lab.classes.size():
			if _lab.classes[index].id == id:
				_lab._hero_type.select(index)
				break
		_lab.demo()
		_combat = _lab.combat
		_lab.set_paused(true)
		_lab._set_flag(true, &"areas")
		_lab._set_flag(id in [&"knight", &"assassin"], &"numbers")
		_lab._set_flag(true, &"healing")
		_ticks(36 if id in [&"firemage", &"alchemist", &"mage", &"archer"] else 12)
		_lab._render_inspection()
		await process_frame
		await RenderingServer.frame_post_draw
		var path := _capture_dir.path_join(String(id) + ".png")
		_check(root.get_texture().get_image().save_png(path) == OK, "captura " + String(id))
	root.size = Vector2i(1024, 768)
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_capture_dir.path_join("viewport-1024x768.png")) == OK,
		"captura do viewport adaptativo")


func _reset() -> void:
	_lab.reset()
	_combat = _lab.combat
	_combat.hero_ai = false
	_combat.enemy_ai = false
	_combat.spawn_enabled = false


func _hero(id: StringName, point: Vector2, rarity: int = 0) -> CombatHero:
	var setup := HeroLoadout.new()
	setup.hero_class = _game.pack_pool.find_class(id)
	setup.rarity = rarity as HeroLoadout.Rarity
	return _combat.add_hero(setup, point)


func _enemy(point: Vector2) -> LightweightEnemy:
	var stats := EnemyStats.new()
	stats.max_hp = 200
	stats.move_speed = 0
	stats.attack_damage = 0
	return _combat.lightweight_enemies.spawn_diagnostic(point, stats, _combat._next_spawn_id)


func _ticks(count: int) -> void:
	for index in count:
		_combat.advance(STEP)


func _near(actual: float, expected: float, label: String) -> void:
	_check(absf(actual - expected) < 0.0001, "%s (%.4f / %.4f)" % [label, actual, expected])


func _check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		_failed = true


func _test_hero_masteries() -> void:
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://tests/fixtures/p02_1_attribute_baseline.json"))
	var observations: Dictionary = baseline.observed_mastery_focals.values
	var progress := MasteryProgress.new(GameSession.MASTERY_CATALOG)
	_check(progress.acquire(&"capacity_1", 5) == 5 and progress.acquire(&"heroes_atk", 7) == 7, "âncora Heroes")
	_test_mastery_gates()
	var cost := 0
	var count := 0
	for tier in [1, 2, 3]:
		for node in progress.catalog.upgrades:
			if node.hero_tier != tier:
				continue
			var before := _measure_mastery(node, false)
			var after := _measure_mastery(node, true)
			var passed := _expected_mastery_result(node, before, after)
			var expected: Dictionary = observations[String(node.id)]
			var tolerance := 0.001 if node.parameter in [&"move_speed", &"projectile_speed"] else 0.0001
			var matches_baseline := absf(before - expected.before) <= tolerance \
				and absf(after - expected.after) <= tolerance
			_check(passed, "%s mudou o resultado do combate (%.4f → %.4f)" % [node.id, before, after])
			_check(matches_baseline, "%s diverge do baseline funcional (%.6f → %.6f vs %.6f → %.6f)" % [
				node.id, before, after, expected.before, expected.after])
			if passed and matches_baseline:
				print("MASTERY_FOCAL_OK ", node.id, " ", before, " → ", after)
			var paid := progress.acquire(node.id, node.cost)
			_check(paid == node.cost and progress.acquire(node.id, 9999) == 0, "compra única " + String(node.id))
			count += 1
			cost += paid
			if count in [3, 4, 19, 20]:
				_check(not progress.tier_unlocked(tier + 1, progress.acquired()), "quatro melhorias de uma classe não liberam o próximo tier")
			await process_frame
	_check(count == 56 and cost == 1878 and progress.catalog.is_valid(), "56 melhorias, 1878 PM e layout válido")
	await _test_normal_mastery_run(progress)
	var restored := MasteryProgress.new(progress.catalog)
	_check(restored.restore_acquired(progress.acquired()) and restored.acquired() == progress.acquired(), "IDs e gates sobrevivem à recarga")
	for config in _lab.classes:
		for rarity in 3:
			_reset()
			var base := HeroLoadout.new()
			base.hero_class = config
			base.rarity = rarity as HeroLoadout.Rarity
			var effective := progress.effective_hero(base)
			var one := _combat.add_hero(effective, ORIGIN)
			var two := _combat.add_hero(progress.effective_hero(base), ORIGIN + Vector2(0, 32))
			_near(one.health.maximum, two.health.maximum, "variantes e duplicatas · HP")
			_near(one.effective_attack(), two.effective_attack(), "variantes e duplicatas · ATK")
			_check(one.skill != two.skill and one.basic != two.basic and effective.effective_skill != HeroSkill.for_class(config.id),
				"variantes e duplicatas · ações isoladas")
		await process_frame


func _measure_mastery(node: MasteryUpgrade, enabled: bool) -> float:
	_reset()
	var base := HeroLoadout.new()
	base.hero_class = _game.pack_pool.find_class(node.hero_id)
	base.rarity = HeroLoadout.Rarity.COMMON
	var ids: Array[StringName] = []
	if enabled:
		ids.append(node.id)
	var hero := _combat.add_hero(_lab.mastery.apply_individual(base, ids), ORIGIN)
	_check(hero.loadout.resolved_profile() != null
		and hero.basic.id == hero.loadout.resolved_profile().basic.id
		and hero.skill.id == hero.loadout.resolved_profile().skill.id,
		"%s usa as ações do resolver no combate" % node.id)
	var baseline := HeroSkill.basic_for_class(node.hero_id) if node.target == MasteryUpgrade.Target.BASIC else HeroSkill.for_class(node.hero_id)
	var enemy_point := Vector2(24, 0)
	var second_point := Vector2(28, 2)
	var ally_point := Vector2(0, -24)
	var support_radius_midpoint := 0.0
	var parameter := node.parameter
	if parameter == &"reach":
		enemy_point.x = (float(baseline.reach) + float(hero.skill.reach if enabled else
			(baseline.reach * node.value if node.operation == MasteryUpgrade.Operation.MULTIPLY else node.value))) * 0.5
		enemy_point.x *= hero.loadout.attack_reach / hero.loadout.hero_class.attack_reach
	if parameter == &"attack_reach":
		enemy_point.x = hero.loadout.hero_class.attack_reach * (1.0 + hero.loadout.hero_class.reach_points * hero.loadout.hero_class.percent_per_point) * 1.05
	if parameter == &"reach_multiplier":
		enemy_point.x = baseline.attack_reach(hero.loadout) * (1.0 + node.value) * 0.5
	if parameter == &"radius":
		var new_radius := node.value if node.operation == MasteryUpgrade.Operation.SET else baseline.radius * node.value
		var midpoint := (baseline.radius + new_radius) * 0.5
		match baseline.action:
			HeroSkill.Action.HEAL, HeroSkill.Action.ANTHEM:
				support_radius_midpoint = midpoint
			HeroSkill.Action.CIRCLE, HeroSkill.Action.JUDGMENT:
				enemy_point.x = midpoint
			_:
				second_point.x = enemy_point.x + midpoint
	if parameter == &"width":
		var center_y := baseline.area_world_offset.y + 24.0
		var midpoint := (baseline.width + node.value) * 0.25 + baseline.area_width_bonus * 0.5
		second_point = Vector2(32, center_y + midpoint)
	var enemy := _enemy(ORIGIN + enemy_point)
	var second := _enemy(ORIGIN + second_point) if parameter in [&"radius", &"width", &"secondary"] and baseline.action != HeroSkill.Action.CIRCLE and baseline.action != HeroSkill.Action.JUDGMENT else null
	var ally := _hero(&"knight", ORIGIN + ally_point)
	if support_radius_midpoint > 0.0:
		var area := HeroActionArea.from_skill(baseline, hero.global_position, Vector2.RIGHT, hero.skill_reach())
		var point := ally.impact_position() if area.uses_impact_point else ally.global_position
		var semiheight: float = support_radius_midpoint * GroundArea.settings.ground_area_y_ratio
		ally.global_position += area.origin + Vector2.UP * semiheight - point
	ally.health.current *= 0.2
	if parameter == &"limit":
		for i in 8:
			_enemy(ORIGIN + Vector2(26 + i, 2))
	var initial_hp := ally.health.current
	if parameter == &"max_hp":
		return hero.health.current
	if parameter == &"move_speed":
		hero.special_remaining = 10.0
		enemy.position = ORIGIN + Vector2(260, 0)
		hero.advance(0.05, _combat.enemy_targets(), _combat.arena.tower.global_position, Rect2(),
			Rect2(0, 0, 1280, 720), 1000)
		return hero.position.distance_to(ORIGIN)
	var use_basic := node.target != MasteryUpgrade.Target.SKILL and parameter != &"mastery_cdr"
	if use_basic:
		_combat.skills.basic_attack(hero, _combat, null, true)
	else:
		_combat.skills.cast(hero, _combat, true)
		if hero.time_to_action_hit() > 0.0:
			_combat.advance(hero.time_to_action_hit())
	if parameter == &"attack_interval":
		return hero._cooldown
	if parameter == &"mastery_cdr":
		return hero.special_remaining
	if parameter == &"projectile_speed":
		var bolt := _combat.projectiles_layer.get_child(0) as CombatProjectile
		var origin := bolt.position
		bolt.advance(0.01)
		return origin.distance_to(bolt.position)
	_ticks(120 if parameter in [&"attack_reach", &"reach_multiplier"] else 35)
	if parameter == &"duration":
		if node.hero_id == &"alchemist":
			_ticks(370)
			return 200.0 - enemy.current_hp()
		var status: SkillStatus = ally.statuses.get(&"anthem")
		return status.remaining if status else 0.0
	match baseline.action if not use_basic else hero.basic.action:
		HeroSkill.Action.HEAL:
			return ally.effective_attack() if parameter == &"blessing_power" else ally.health.current - initial_hp
		HeroSkill.Action.ANTHEM:
			return ally.attack_rate_multiplier()
		HeroSkill.Action.JUDGMENT:
			if parameter == &"magnitude":
				var shield := ally.health.shield
				ally.health.take_damage(shield + 0.2)
				return shield
		HeroSkill.Action.SUMMON:
			var summon := _combat._heroes.back() as CombatHero
			return summon.health.maximum if parameter == &"magnitude" else summon.effective_attack()
	if parameter == &"limit":
		return _lab.metrics.units[hero.spawn_id].hits
	if parameter == &"secondary" and node.hero_id in [&"alchemist", &"druid"]:
		_ticks(90)
		return 200.0 - enemy.current_hp()
	if second and (parameter in [&"width", &"secondary"] or (parameter == &"radius" and node.hero_id not in [&"bard", &"cleric"])):
		return 200.0 - second.current_hp()
	return 200.0 - enemy.current_hp()

func _expected_mastery_result(node: MasteryUpgrade, before: float, after: float) -> bool:
	match node.parameter:
		&"max_hp": return is_equal_approx(after, before + node.value)
		&"attack_damage", &"attack_interval", &"move_speed", &"projectile_speed":
			return before > 0.0 and absf(after - before * node.value) < 0.001
		&"mastery_cdr": return is_equal_approx(after, 3.8)
		&"limit": return is_equal_approx(after, node.value) and before < after
		&"duration":
			if node.hero_id == &"alchemist":
				return after > before
			return is_equal_approx(after - before, 0.5)
	return after > before + 0.001


func _test_normal_mastery_run(progress: MasteryProgress) -> void:
	var game: GameSession = SESSION.instantiate()
	game.save_path = "user://hero-masteries-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(game)
	game.mastery_crystals = 2000
	for id in progress.acquired():
		_check(game.buy_upgrade(id), "compra e save da sessão " + String(id))
	for id: StringName in [&"tower_atk", &"tower_hp", &"tower_atk_spd"]:
		_check(game.buy_upgrade(id), "compra da torre para comparar Run e Hero Lab")
	_check(game.buy_offer(0) and game.start_preparation(704) and game.open_pack(0), "pacote pago na arena principal")
	var revealed := game.revealed_pack(0)
	var invalid := HeroLoadout.new()
	invalid.hero_class = revealed.hero_class.duplicate() as HeroConfig
	invalid.hero_class.attack_interval = 0.0
	game._revealed[0] = invalid
	var reservation_count := game.shop.reservation_count()
	_check(not game.launch_combat() and game.phase == GameSession.Phase.PREPARATION
		and not game.arena.combat.running and game.shop.reservation_count() == reservation_count,
		"Run não consome reservas nem publica combate com ficha inválida")
	game._revealed[0] = revealed
	if game.opened_count == 1 and game.launch_combat():
		var hero := game.arena.combat._heroes[0]
		_check(hero.loadout.effective_basic != null and hero.loadout.effective_skill != null, "run principal aplica a cadeia da classe sorteada")
		var previous_mastery := _lab.mastery
		var previous_enabled := _lab._mastery.button_pressed
		var lab_mastery := MasteryProgress.new(progress.catalog)
		_check(lab_mastery.restore_acquired(game.mastery.acquired()), "perfil de maestrias copiado para comparar Run e Lab")
		_lab.mastery = lab_mastery
		_lab._mastery.set_pressed_no_signal(true)
		_reset()
		var lab_hero := _combat.add_hero(_lab._resolve_loadout(game.revealed_pack(0)), ORIGIN)
		_check(hero.loadout.resolved_profile().attributes.values == lab_hero.loadout.resolved_profile().attributes.values,
			"Run e Hero Lab resolvem os mesmos campos para a mesma ficha e maestrias")
		_near(hero.effective_attack(), lab_hero.effective_attack(), "Run e Hero Lab · ATK aplicado")
		_near(hero.skill_cooldown(), lab_hero.skill_cooldown(), "Run e Hero Lab · recarga aplicada")
		_near(hero.effective_reach(), lab_hero.effective_reach(), "Run e Hero Lab · alcance aplicado")
		_near(game.arena.tower.health.maximum, _lab.arena.tower.health.maximum, "Run e Hero Lab · HP máximo da torre")
		_near(game.arena.tower.health.current, _lab.arena.tower.health.current, "Run e Hero Lab · HP inicial da torre")
		_near(game.arena.tower.attack_interval, _lab.arena.tower.attack_interval, "Run e Hero Lab · intervalo da torre")
		_check(game.arena.tower.attack_damage == _lab.arena.tower.attack_damage, "Run e Hero Lab · ATK da torre")
		_lab.mastery = previous_mastery
		_lab._mastery.set_pressed_no_signal(previous_enabled)
		game.arena.tower.health.take_damage(game.arena.tower.health.maximum)
		await game.arena.tower.destruction_display.timeout
		var saved := ProgressSave.read(game.save_path)
		_check(saved.version == ProgressSave.VERSION and saved.acquired.size() == progress.acquired().size() + 3
			and saved.mastery == game.mastery_crystals, "save v3 após resultado preserva aquisições e saldo")
	else:
		_check(false, "combate da sessão iniciou")
	game.queue_free()

func _capture_masteries() -> void:
	for index in _lab.classes.size():
		if _lab.classes[index].id == &"cleric":
			_lab._hero_type.select(index)
			break
	_lab._select_class_masteries()
	_lab.demo()
	_lab._tabs.current_tab = 2
	_combat = _lab.combat
	await physics_frame
	_ticks(30)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := _capture_dir.path_join("maestrias-cleric.png")
	_check(root.get_texture().get_image().save_png(path) == OK, "captura do painel de maestrias")

func _test_mastery_gates() -> void:
	var progress := MasteryProgress.new(GameSession.MASTERY_CATALOG)
	progress.acquire(&"capacity_1", 5)
	progress.acquire(&"heroes_atk", 7)
	for tier in [1, 2]:
		var first: Array[MasteryUpgrade] = []
		var next: MasteryUpgrade
		for node in progress.catalog.upgrades:
			if node.hero_tier == tier and node.hero_order == 1:
				first.append(node)
			if node.hero_tier == tier + 1 and node.hero_order == 1 and not next:
				next = node
		for index in 4:
			_check(not progress.is_revealed(next.id) and progress.acquire(next.id, 9999) == 0,
				"gate bloqueia a compra T%d com %d aquisições" % [tier + 1, index])
			_check(progress.acquire(first[index].id, first[index].cost) == first[index].cost, "compra de entrada no tier")
		_check(progress.is_revealed(next.id) and progress.state(next.id, 0) == MasteryProgress.State.INSUFFICIENT,
			"quatro melhorias em classes distintas revelam T%d com zero PM" % (tier + 1))
