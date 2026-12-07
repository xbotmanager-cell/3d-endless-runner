extends Node3D

const HERO_COLOR = Color(0.05, 0.72, 1.0)
const ENEMY_COLOR = Color(0.95, 0.12, 0.28)
var hero: CharacterBody3D
var enemy: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var health := 100.0
var enemy_health := 60.0
var score := 0
var wave := 1
var energy := 100.0
var move_vector := Vector2.ZERO
var attack_cooldown := 0.0
var power_cooldown := 0.0
var dodge_time := 0.0
var paused := false
var game_over := false
var combo := 0
var combo_timer := 0.0
var enemies_left := 1
var arena_floor: MeshInstance3D
var health_bar: ProgressBar
var energy_bar: ProgressBar
var score_label: Label
var wave_label: Label
var message_label: Label
var pause_button: Button
var overlay: ColorRect
var stage_colors := [Color(0.035,0.08,0.15), Color(0.12,0.045,0.16), Color(0.04,0.13,0.12), Color(0.14,0.07,0.025)]

func _ready() -> void:
	_setup_world()
	_spawn_hero()
	_spawn_enemy()
	_build_hud()
	paused = true
	overlay.visible = true
	_update_hud()
	message_label.text = "WAVE 1  •  ELIMINATE THE ENEMY"

func _setup_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42,0.52,0.72)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-28,0)
	sun.light_energy = 1.6
	add_child(sun)
	arena_floor = MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(22,22)
	arena_floor.mesh = floor_mesh
	arena_floor.position.y = -0.12
	arena_floor.material_override = _mat(stage_colors[0], 0.25, 0.55)
	add_child(arena_floor)
	for i in range(4):
		var wall := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(22,2,0.35) if i < 2 else Vector3(0.35,2,22)
		wall.mesh = box
		wall.position = Vector3(0,0.9,-11 if i == 0 else 11) if i < 2 else Vector3(-11 if i == 2 else 11,0.9,0)
		wall.material_override = _mat(Color(0.025,0.12,0.2),0.2,0.4)
		add_child(wall)
	camera = Camera3D.new()
	camera.position = Vector3(0,8,11)
	camera.rotation_degrees = Vector3(-32,0,0)
	camera.current = true
	camera.fov = 68
	add_child(camera)

func _mat(color: Color, metallic := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m

func _make_fighter(color: Color, is_hero: bool) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = "Hero" if is_hero else "Enemy"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.65
	var torso := MeshInstance3D.new()
	torso.mesh = capsule
	torso.position.y = 1.0
	torso.material_override = _mat(color,0.35,0.3)
	body.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.3
	head_mesh.height = 0.6
	head.mesh = head_mesh
	head.position.y = 2.0
	head.material_override = _mat(Color(0.88,0.67,0.55) if is_hero else Color(0.35,0.12,0.16),0.05,0.55)
	body.add_child(head)
	for side in [-1.0,1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.13
		arm_mesh.height = 0.9
		arm.mesh = arm_mesh
		arm.position = Vector3(side*0.55,1.05,0)
		arm.rotation_degrees.z = side*12
		arm.material_override = _mat(color.lightened(0.18),0.2,0.4)
		body.add_child(arm)
		var leg := MeshInstance3D.new()
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.16
		leg_mesh.height = 0.75
		leg.mesh = leg_mesh
		leg.position = Vector3(side*0.22,0.35,0)
		leg.material_override = _mat(Color(0.035,0.055,0.09),0.45,0.45)
		body.add_child(leg)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 2.1
	collider.shape = shape
	collider.position.y = 1.0
	body.add_child(collider)
	return body

func _spawn_hero() -> void:
	hero = _make_fighter(HERO_COLOR,true)
	hero.position = Vector3(0,0,3)
	add_child(hero)

func _spawn_enemy() -> void:
	if is_instance_valid(enemy):
		enemy.queue_free()
	enemy = _make_fighter(ENEMY_COLOR,false)
	enemy.position = Vector3(randf_range(-3.5,3.5),0,-3.5)
	add_child(enemy)
	enemy_health = 55.0 + wave * 12.0
	enemies_left = 1 + int(wave / 3)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var top := HBoxContainer.new()
	top.position = Vector2(22,18)
	top.size = Vector2(420,75)
	root.add_child(top)
	var stats := VBoxContainer.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(stats)
	var htitle := Label.new()
	htitle.text = "HERO VITALS"
	htitle.add_theme_font_size_override("font_size",14)
	stats.add_child(htitle)
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(260,18)
	health_bar.max_value = 100
	stats.add_child(health_bar)
	var etitle := Label.new()
	etitle.text = "ENERGY"
	etitle.add_theme_font_size_override("font_size",12)
	stats.add_child(etitle)
	energy_bar = ProgressBar.new()
	energy_bar.custom_minimum_size = Vector2(220,12)
	energy_bar.max_value = 100
	stats.add_child(energy_bar)
	var info := VBoxContainer.new()
	info.position = Vector2(0,22)
	info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	info.size = Vector2(220,65)
	info.position.x = -110
	root.add_child(info)
	wave_label = Label.new()
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_label.add_theme_font_size_override("font_size",22)
	info.add_child(wave_label)
	score_label = Label.new()
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(score_label)
	pause_button = _button("Ⅱ",Vector2(-70,18),Vector2(48,48),root)
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.pressed.connect(_toggle_pause)
	message_label = Label.new()
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	message_label.position = Vector2(-190,100)
	message_label.size = Vector2(380,34)
	message_label.add_theme_font_size_override("font_size",15)
	message_label.add_theme_color_override("font_color",Color(0.45,0.9,1))
	root.add_child(message_label)
	var controls := Control.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(controls)
	_add_hold_button("◀",Vector2(24,-112),Vector2(58,58),controls,Vector2(-1,0))
	_add_hold_button("▶",Vector2(148,-112),Vector2(58,58),controls,Vector2(1,0))
	_add_hold_button("▲",Vector2(86,-174),Vector2(58,58),controls,Vector2(0,-1))
	_add_hold_button("▼",Vector2(86,-50),Vector2(58,58),controls,Vector2(0,1))
	var attack := _button("PUNCH",Vector2(-100,-90),Vector2(88,64),controls)
	attack.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	attack.pressed.connect(_attack)
	var power := _button("POWER",Vector2(-198,-166),Vector2(88,64),controls)
	power.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	power.pressed.connect(_power_attack)
	var dodge := _button("DODGE",Vector2(-100,-166),Vector2(88,64),controls)
	dodge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dodge.pressed.connect(_dodge)
	var weapon := _button("BLADE",Vector2(-198,-90),Vector2(88,64),controls)
	weapon.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon.pressed.connect(_weapon_attack)
	overlay = ColorRect.new()
	overlay.color = Color(0.01,0.025,0.07,0.88)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	root.add_child(overlay)
	var panel := VBoxContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-150,-100)
	panel.size = Vector2(300,200)
	overlay.add_child(panel)
	var title := Label.new()
	title.name = "OverlayTitle"
	title.text = "SUPERHERO ARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",30)
	panel.add_child(title)
	var guide := Label.new()
	guide.text = "Move with the left pad. PUNCH for combos • BLADE for heavy hits • POWER for Nova • DODGE to evade."
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(guide)
	var start := Button.new()
	start.text = "START BATTLE"
	start.custom_minimum_size.y = 48
	start.pressed.connect(_start_game)
	panel.add_child(start)
	var resume := Button.new()
	resume.text = "RESUME"
	resume.custom_minimum_size.y = 48
	resume.pressed.connect(_toggle_pause)
	panel.add_child(resume)
	var retry := Button.new()
	retry.text = "RESTART"
	retry.custom_minimum_size.y = 48
	retry.pressed.connect(_restart)
	panel.add_child(retry)

func _button(text_value: String, pos: Vector2, size_value: Vector2, parent: Control) -> Button:
	var b := Button.new()
	b.text = text_value
	b.position = pos
	b.size = size_value
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",Color.WHITE)
	b.add_theme_stylebox_override("normal",_button_style(Color(0.035,0.18,0.28,0.88)))
	b.add_theme_stylebox_override("pressed",_button_style(Color(0.0,0.55,0.8,0.95)))
	parent.add_child(b)
	return b

func _button_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = 16
	s.corner_radius_top_right = 16
	s.corner_radius_bottom_left = 16
	s.corner_radius_bottom_right = 16
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = Color(0.15,0.72,1,0.75)
	return s

func _add_hold_button(label_text: String, pos: Vector2, size_value: Vector2, parent: Control, direction: Vector2) -> void:
	var b := _button(label_text,pos,size_value,parent)
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	b.button_down.connect(func(): move_vector = direction)
	b.button_up.connect(_release_move.bind(direction))

func _release_move(direction: Vector2) -> void:\n\tif move_vector == direction:\n\t\tmove_vector = Vector2.ZERO\n\nfunc _physics_process(delta: float) -> void:
	if paused or game_over:
		return
	attack_cooldown = maxf(0,attack_cooldown-delta)
	power_cooldown = maxf(0,power_cooldown-delta)
	dodge_time = maxf(0,dodge_time-delta)
	combo_timer = maxf(0,combo_timer-delta)
	if combo_timer == 0:
		combo = 0
	energy = minf(100,energy+delta*5)
	var dir := Vector3(move_vector.x,0,move_vector.y)
	hero.velocity.x = dir.x * (9.0 if dodge_time > 0 else 5.2)
	hero.velocity.z = dir.z * (9.0 if dodge_time > 0 else 5.2)
	hero.move_and_slide()
	if dir.length() > 0.1:
		hero.look_at(hero.global_position + dir,Vector3.UP)
	if is_instance_valid(enemy):
		var to_hero := hero.global_position - enemy.global_position
		to_hero.y = 0
		if to_hero.length() > 1.45:
			enemy.velocity = to_hero.normalized() * (1.3 + wave*0.12)
		else:
			enemy.velocity = Vector3.ZERO
			enemy.look_at(hero.global_position,Vector3.UP)
			health -= delta * (5.0 + wave*0.6)
			if health <= 0:
				health = 0
				_end_game()
		enemy.move_and_slide()
	camera.global_position = camera.global_position.lerp(hero.global_position + Vector3(0,7.2,9.5),delta*3.5)
	camera.look_at(hero.global_position + Vector3(0,0.8,0),Vector3.UP)
	_update_hud()

func _attack() -> void:
	if paused or game_over or attack_cooldown > 0:
		return
	attack_cooldown = 0.38
	combo = combo + 1 if combo_timer > 0 else 1
	combo_timer = 1.2
	if is_instance_valid(enemy) and hero.global_position.distance_to(enemy.global_position) < 2.4:
		var damage := 14.0 + min(combo,4)*3.0
		_damage_enemy(damage)
		message_label.text = "COMBO x%d  •  %d DAMAGE" % [combo,int(damage)]
	else:
		message_label.text = "MOVE CLOSER TO STRIKE"

func _weapon_attack() -> void:
	if paused or game_over or attack_cooldown > 0:
		return
	attack_cooldown = 0.7
	if is_instance_valid(enemy) and hero.global_position.distance_to(enemy.global_position) < 3.2:
		_damage_enemy(30.0)
		message_label.text = "ENERGY BLADE HIT!"
	else:
		message_label.text = "BLADE OUT OF RANGE"

func _power_attack() -> void:
	if paused or game_over or power_cooldown > 0:
		return
	if energy < 35:
		message_label.text = "NOT ENOUGH ENERGY"
		return
	energy -= 35
	power_cooldown = 2.0
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.05,0.65,1)
	flash.light_energy = 5
	flash.omni_range = 7
	flash.position = hero.position + Vector3(0,1,0)
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash,"light_energy",0.0,0.35)
	tw.tween_callback(flash.queue_free)
	if is_instance_valid(enemy) and hero.global_position.distance_to(enemy.global_position) < 7.0:
		_damage_enemy(42.0 + wave*2)
		message_label.text = "NOVA BLAST!"
	else:
		message_label.text = "NOVA BLAST — MISSED"

func _dodge() -> void:
	if paused or game_over:
		return
	dodge_time = 0.42
	var away := hero.global_position - (enemy.global_position if is_instance_valid(enemy) else Vector3.ZERO)
	away.y = 0
	if away.length() > 0.1:
		hero.velocity = away.normalized()*11

func _damage_enemy(amount: float) -> void:
	if not is_instance_valid(enemy):
		return
	enemy_health -= amount
	enemy.scale = Vector3(1.12,0.9,1.12)
	var tween := create_tween()
	tween.tween_property(enemy,"scale",Vector3.ONE,0.12)
	if enemy_health <= 0:
		score += 100 + wave*25
		if enemies_left > 1:
			enemies_left -= 1
			_spawn_enemy()
		else:
			wave += 1
			_stage_change()
			_spawn_enemy()
			message_label.text = "WAVE %d — NEW CHALLENGE" % wave

func _stage_change() -> void:
	arena_floor.material_override = _mat(stage_colors[(wave-1)%stage_colors.size()],0.25,0.55)
	if is_instance_valid(enemy):
		enemy.queue_free()

func _update_hud() -> void:
	if is_instance_valid(health_bar):
		health_bar.value = health
		energy_bar.value = energy
		score_label.text = "SCORE  %06d" % score
		wave_label.text = "WAVE %02d" % wave

func _start_game() -> void:
	paused = false
	overlay.visible = false

func _toggle_pause() -> void:
	if game_over:
		return
	paused = not paused
	overlay.visible = paused
	var title = overlay.find_child("OverlayTitle",true,false)
	if title:
		title.text = "PAUSED"

func _end_game() -> void:
	game_over = true
	paused = true
	overlay.visible = true
	var title = overlay.find_child("OverlayTitle",true,false)
	if title:
		title.text = "GAME OVER\nSCORE %d" % score

func _restart() -> void:
	get_tree().reload_current_scene()
