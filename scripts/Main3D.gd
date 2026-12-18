extends Node3D

# Castle Guardians 3D - isometrischer Prototyp
# PC-Steuerung: WASD/Pfeiltasten bewegen den Helden.
# Klick auf freie Plattform: Turm bauen. Klick auf Turm: Upgrade.
# Leertaste oder Button: naechste Gegnerwelle.

const PATH_POINTS: Array[Vector3] = [
    Vector3(-12, 0, -7), Vector3(-7, 0, -7), Vector3(-7, 0, -1),
    Vector3(-1, 0, -1), Vector3(-1, 0, -7), Vector3(5, 0, -7),
    Vector3(5, 0, 5), Vector3(11, 0, 5)
]
const BUILD_SLOTS: Array[Vector3] = [
    Vector3(-10, 0, -2.5), Vector3(-4.5, 0, -3.5),
    Vector3(-3.5, 0, 1.5), Vector3(2, 0, -4.5),
    Vector3(7, 0, 1.5), Vector3(8.5, 0, 7.5)
]
const HERO_MOVE_SPEED := 6.0
const HERO_ATTACK_RADIUS := 5.2
const HERO_ATTACK_COOLDOWN := 0.65

var gold := 180
var castle_hp := 20
var wave := 0
var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var wave_active := false
var remaining_to_spawn := 0
var spawn_timer := 0.0
var hero_attack_timer := 0.0
var hero: Node3D
var hero_visual: Node3D
var attack_ring: MeshInstance3D
var enemy_root: Node3D
var tower_root: Node3D
var ui_gold: Label
var ui_castle: Label
var ui_wave: Label
var ui_message: Label
var wave_button: Button
var message: String = "Held greift Gegner im goldenen Kreis automatisch an."
var message_timer := 0.0
var game_over := false

func _ready() -> void:
    _setup_world()
    _setup_path()
    _setup_castle()
    _setup_hero()
    _setup_towers()
    _setup_ui()
    _refresh_ui()

func _process(delta: float) -> void:
    if game_over:
        return
    _move_hero(delta)
    _move_enemies(delta)
    _update_towers(delta)
    _hero_auto_attack(delta)
    if wave_active:
        spawn_timer -= delta
        if remaining_to_spawn > 0 and spawn_timer <= 0.0:
            _spawn_enemy()
            remaining_to_spawn -= 1
            spawn_timer = 1.05
        if remaining_to_spawn == 0 and enemies.is_empty():
            wave_active = false
            _set_message("Welle geschafft! Starte die naechste Welle.")
    if message_timer > 0.0:
        message_timer -= delta
    _refresh_ui()

func _setup_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color("#6d8fa8")
    sky_mat.sky_horizon_color = Color("#d4c6a5")
    sky_mat.ground_bottom_color = Color("#344338")
    sky_mat.ground_horizon_color = Color("#a99b7c")
    environment.sky.sky_material = sky_mat
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#c9d2d7")
    environment.ambient_light_energy = 0.7
    env.environment = environment
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52, -32, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 23.0
    camera.position = Vector3(0, 19, 18)
    # Fixed isometric-style tilt; avoids calling look_at() during _ready().
    camera.rotation_degrees = Vector3(-46.5, 0.0, 0.0)
    camera.current = true
    add_child(camera)

    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(30, 22)
    ground.mesh = plane
    ground.position = Vector3(0, -0.18, 0)
    ground.material_override = _mat("#688b50", 0.95)
    add_child(ground)

    # Decorative grass clumps around the map
    for i in range(75):
        var x := randf_range(-14.0, 14.0)
        var z := randf_range(-10.0, 10.0)
        if _near_path(Vector3(x, 0, z), 1.2):
            continue
        var tuft := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = 0.12
        mesh.height = 0.25
        tuft.mesh = mesh
        tuft.position = Vector3(x, 0.0, z)
        tuft.scale = Vector3(1.0, 0.7, 1.0)
        tuft.material_override = _mat("#87a85b")
        add_child(tuft)

func _near_path(p: Vector3, threshold: float) -> bool:
    for i in range(PATH_POINTS.size() - 1):
        if _distance_to_segment(p, PATH_POINTS[i], PATH_POINTS[i + 1]) < threshold:
            return true
    return false

func _distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
    var ab := b - a
    var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
    return p.distance_to(a + ab * t)

func _setup_path() -> void:
    for i in range(PATH_POINTS.size() - 1):
        var a := PATH_POINTS[i]
        var b := PATH_POINTS[i + 1]
        var mid := (a + b) * 0.5
        var length := a.distance_to(b)
        var road := _box(Vector3(length, 0.10, 2.15), "#a98559")
        road.position = Vector3(mid.x, -0.06, mid.z)
        road.rotation.y = atan2((b - a).x, (b - a).z)
        add_child(road)
        var edge1 := _box(Vector3(length, 0.12, 0.12), "#d0b181")
        edge1.position = Vector3(mid.x, 0.01, mid.z - 1.08)
        edge1.rotation.y = road.rotation.y
        add_child(edge1)
        var edge2 := _box(Vector3(length, 0.12, 0.12), "#d0b181")
        edge2.position = Vector3(mid.x, 0.01, mid.z + 1.08)
        edge2.rotation.y = road.rotation.y
        add_child(edge2)

    var spawn_marker := _cylinder(0.95, 0.12, "#633d91")
    spawn_marker.position = PATH_POINTS[0] + Vector3(0, 0.03, 0)
    add_child(spawn_marker)
    var spawn_label := _label_3d("SPAWN", Vector3(0, 1.8, 0), 0.65)
    spawn_label.position = PATH_POINTS[0] + Vector3(0, 0, -1.7)
    add_child(spawn_label)

func _setup_castle() -> void:
    var castle_pos := PATH_POINTS[PATH_POINTS.size() - 1] + Vector3(2.2, 0, 0)
    var base := _box(Vector3(3.0, 1.3, 3.0), "#a99a82")
    base.position = castle_pos + Vector3(0, 0.65, 0)
    add_child(base)
    var keep := _box(Vector3(1.35, 3.6, 1.35), "#c8b99c")
    keep.position = castle_pos + Vector3(0, 2.45, 0)
    add_child(keep)
    for offset in [Vector3(-1.0, 2.0, -1.0), Vector3(1.0, 2.0, -1.0), Vector3(-1.0, 2.0, 1.0), Vector3(1.0, 2.0, 1.0)]:
        var tower := _cylinder(0.48, 3.0, "#b9a88d")
        tower.position = castle_pos + offset + Vector3(0, 1.5, 0)
        add_child(tower)
        var roof := _cone(0.58, 0.8, "#8d3f37")
        roof.position = tower.position + Vector3(0, 1.9, 0)
        add_child(roof)
    var gate := _box(Vector3(0.9, 1.35, 0.18), "#49352a")
    gate.position = castle_pos + Vector3(0, 0.7, 1.52)
    add_child(gate)
    var title := _label_3d("BURG", Vector3(0, 3.7, 0), 0.8)
    title.position = castle_pos
    add_child(title)

func _setup_hero() -> void:
    hero = Node3D.new()
    hero.position = Vector3(-11, 0, 1.0)
    add_child(hero)

    # Transparenter Angriffsring auf dem Boden
    attack_ring = MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = HERO_ATTACK_RADIUS - 0.055
    torus.outer_radius = HERO_ATTACK_RADIUS
    torus.rings = 8
    torus.ring_segments = 64
    attack_ring.mesh = torus
    attack_ring.position.y = 0.045
    attack_ring.material_override = _mat_alpha("#f3d45c", 0.48, true)
    hero.add_child(attack_ring)

    hero_visual = Node3D.new()
    hero.add_child(hero_visual)
    _build_tiger_and_rider(hero_visual)

func _build_tiger_and_rider(root: Node3D) -> void:
    # Tiger body, head, legs, tail and stripes
    var body := _sphere(Vector3(1.45, 0.72, 0.68), "#d98a35")
    body.position = Vector3(0, 0.95, 0)
    root.add_child(body)
    var chest := _sphere(Vector3(0.60, 0.68, 0.62), "#e59a43")
    chest.position = Vector3(0.48, 1.0, 0)
    root.add_child(chest)
    var head := _sphere(Vector3(0.62, 0.62, 0.58), "#e49a42")
    head.position = Vector3(0.83, 1.25, 0)
    root.add_child(head)
    var muzzle := _sphere(Vector3(0.30, 0.23, 0.34), "#f0d7b4")
    muzzle.position = Vector3(1.22, 1.12, 0)
    root.add_child(muzzle)
    for z in [-0.38, 0.38]:
        var ear := _sphere(Vector3(0.18, 0.22, 0.17), "#bd7130")
        ear.position = Vector3(0.68, 1.72, z)
        root.add_child(ear)
        var eye := _sphere(Vector3(0.07, 0.08, 0.07), "#241b16")
        eye.position = Vector3(1.17, 1.35, z * 0.72)
        root.add_child(eye)
    for x in [-0.48, 0.48]:
        for z in [-0.42, 0.42]:
            var leg := _cylinder(0.16, 0.72, "#d98a35")
            leg.position = Vector3(x, 0.42, z)
            root.add_child(leg)
            var paw := _sphere(Vector3(0.24, 0.16, 0.23), "#e5bd8c")
            paw.position = Vector3(x, 0.12, z)
            root.add_child(paw)
    var tail := _cylinder(0.11, 1.05, "#d98a35")
    tail.position = Vector3(-0.95, 1.05, 0)
    tail.rotation.z = -1.0
    root.add_child(tail)
    for i in range(4):
        var stripe := _box(Vector3(0.12, 0.68, 0.08), "#39251d")
        stripe.position = Vector3(-0.45 + i * 0.28, 1.05, -0.34)
        stripe.rotation.z = -0.32
        root.add_child(stripe)
    # Rider saddle
    var saddle := _box(Vector3(0.72, 0.16, 0.72), "#6e3826")
    saddle.position = Vector3(-0.05, 1.42, 0)
    root.add_child(saddle)
    # Rider torso, head, helmet and arms
    var torso := _sphere(Vector3(0.38, 0.58, 0.38), "#315d8a")
    torso.position = Vector3(-0.08, 1.95, 0)
    root.add_child(torso)
    var rider_head := _sphere(Vector3(0.29, 0.30, 0.29), "#e6bd91")
    rider_head.position = Vector3(0.02, 2.48, 0)
    root.add_child(rider_head)
    var helmet := _sphere(Vector3(0.34, 0.18, 0.34), "#b58b3e")
    helmet.position = Vector3(0.02, 2.68, 0)
    root.add_child(helmet)
    var cape := _box(Vector3(0.12, 0.65, 0.58), "#8f3035")
    cape.position = Vector3(-0.42, 1.95, 0)
    root.add_child(cape)
    var lance := _cylinder(0.045, 1.45, "#d6c6a1")
    lance.position = Vector3(0.45, 2.05, -0.30)
    lance.rotation.z = -0.25
    root.add_child(lance)

func _setup_towers() -> void:
    tower_root = Node3D.new()
    add_child(tower_root)
    enemy_root = Node3D.new()
    add_child(enemy_root)
    for slot in BUILD_SLOTS:
        var pad := _cylinder(0.78, 0.18, "#c8a95e")
        pad.position = slot + Vector3(0, 0.05, 0)
        add_child(pad)
        var inner := _cylinder(0.58, 0.08, "#e4d18c")
        inner.position = slot + Vector3(0, 0.16, 0)
        add_child(inner)

func _build_tower_model(pos: Vector3, level: int) -> Node3D:
    var root := Node3D.new()
    root.position = pos
    tower_root.add_child(root)
    var base := _cylinder(0.72, 0.35, "#76634b")
    base.position.y = 0.22
    root.add_child(base)
    var shaft := _cylinder(0.43, 1.25 + level * 0.35, "#b8a17e")
    shaft.position.y = 0.95 + level * 0.18
    root.add_child(shaft)
    var top := _cylinder(0.62, 0.22, "#594633")
    top.position.y = 1.62 + level * 0.35
    root.add_child(top)
    var roof := _cone(0.72 + level * 0.08, 0.75 + level * 0.18, ["#9a493b", "#4d7790", "#b58a36"][level - 1])
    roof.position.y = 2.1 + level * 0.42
    root.add_child(roof)
    # Each upgrade adds a visible extra banner/ring and a taller roof.
    for i in range(level):
        var band := _torus(0.48 + i * 0.04, 0.07, ["#d9b45c", "#8bc5d8", "#f0d67a"][i])
        band.position.y = 0.65 + i * 0.38
        root.add_child(band)
    if level >= 2:
        var flagpole := _cylinder(0.035, 1.15, "#d9d0b9")
        flagpole.position = Vector3(0, 3.15 + level * 0.35, 0)
        root.add_child(flagpole)
        var flag := _box(Vector3(0.58, 0.34, 0.05), "#4f91b8")
        flag.position = flagpole.position + Vector3(0.28, 0.32, 0)
        root.add_child(flag)
    if level >= 3:
        var crystal := _sphere(Vector3(0.24, 0.34, 0.24), "#8fe6ed")
        crystal.position = Vector3(0, 3.8, 0)
        root.add_child(crystal)
    return root

func _spawn_enemy() -> void:
    var model := Node3D.new()
    enemy_root.add_child(model)
    var body := _sphere(Vector3(0.52, 0.68, 0.48), "#6c8c42")
    body.position.y = 0.72
    model.add_child(body)
    var head := _sphere(Vector3(0.42, 0.42, 0.42), "#83a84e")
    head.position = Vector3(0.32, 1.18, 0)
    model.add_child(head)
    for z in [-0.22, 0.22]:
        var eye := _sphere(Vector3(0.07, 0.08, 0.06), "#f7e6a4")
        eye.position = Vector3(0.62, 1.23, z)
        model.add_child(eye)
    var club := _cylinder(0.10, 0.95, "#70513a")
    club.position = Vector3(-0.42, 0.95, 0.45)
    club.rotation.z = -0.5
    model.add_child(club)
    model.position = PATH_POINTS[0]
    enemies.append({
        "node": model, "segment": 0, "progress": 0.0,
        "hp": 48.0 + wave * 10.0, "max_hp": 48.0 + wave * 10.0,
        "speed": 2.0 + minf(wave * 0.07, 0.8)
    })

func _move_enemies(delta: float) -> void:
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        var seg: int = int(e["segment"])
        var a: Vector3 = PATH_POINTS[seg]
        var b: Vector3 = PATH_POINTS[seg + 1]
        var length := a.distance_to(b)
        var travelled := float(e["progress"]) * length + float(e["speed"]) * delta
        if travelled >= length:
            if seg >= PATH_POINTS.size() - 2:
                e["node"].queue_free()
                enemies.remove_at(i)
                castle_hp -= 1
                if castle_hp <= 0:
                    game_over = true
                    _set_message("Die Burg ist gefallen! Druecke R zum Neustart.")
                continue
            e["segment"] = seg + 1
            e["progress"] = 0.0
        else:
            e["progress"] = travelled / length
        var new_seg: int = int(e["segment"])
        var p: Vector3 = PATH_POINTS[new_seg].lerp(PATH_POINTS[new_seg + 1], float(e["progress"]))
        e["node"].position = p
        e["node"].look_at(p + (PATH_POINTS[new_seg + 1] - PATH_POINTS[new_seg]), Vector3.UP)
        enemies[i] = e

func _move_hero(delta: float) -> void:
    var input_dir := Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )
    if Input.is_key_pressed(KEY_A): input_dir.x -= 1.0
    if Input.is_key_pressed(KEY_D): input_dir.x += 1.0
    if Input.is_key_pressed(KEY_W): input_dir.y -= 1.0
    if Input.is_key_pressed(KEY_S): input_dir.y += 1.0
    if input_dir.length() > 0.05:
        input_dir = input_dir.normalized()
        var move := Vector3(input_dir.x, 0, input_dir.y) * HERO_MOVE_SPEED * delta
        hero.position.x = clampf(hero.position.x + move.x, -13.5, 13.5)
        hero.position.z = clampf(hero.position.z + move.z, -9.5, 9.5)
        hero_visual.rotation.y = atan2(-input_dir.x, -input_dir.y)

func _hero_auto_attack(delta: float) -> void:
    hero_attack_timer -= delta
    if hero_attack_timer > 0.0:
        return
    var target_index := -1
    var best_distance := HERO_ATTACK_RADIUS
    for i in range(enemies.size()):
        var d: float = hero.position.distance_to(enemies[i]["node"].position)
        if d < best_distance:
            best_distance = d
            target_index = i
    if target_index >= 0:
        enemies[target_index]["hp"] = float(enemies[target_index]["hp"]) - 24.0
        hero_attack_timer = HERO_ATTACK_COOLDOWN
        if float(enemies[target_index]["hp"]) <= 0.0:
            enemies[target_index]["node"].queue_free()
            enemies.remove_at(target_index)
            gold += 15

func _update_towers(delta: float) -> void:
    for tower in towers:
        tower["cooldown"] = maxf(0.0, float(tower["cooldown"]) - delta)
        if float(tower["cooldown"]) > 0.0:
            continue
        var target_index := -1
        var best := float(tower["range"])
        for i in range(enemies.size()):
            var d: float = tower["position"].distance_to(enemies[i]["node"].position)
            if d < best:
                best = d
                target_index = i
        if target_index >= 0:
            enemies[target_index]["hp"] = float(enemies[target_index]["hp"]) - (22.0 + int(tower["level"]) * 12.0)
            tower["cooldown"] = 0.85
            if float(enemies[target_index]["hp"]) <= 0.0:
                enemies[target_index]["node"].queue_free()
                enemies.remove_at(target_index)
                gold += 15

func _setup_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 18)
    panel.custom_minimum_size = Vector2(245, 112)
    layer.add_child(panel)
    var vbox := VBoxContainer.new()
    panel.add_child(vbox)
    ui_gold = Label.new()
    ui_gold.add_theme_font_size_override("font_size", 22)
    vbox.add_child(ui_gold)
    ui_castle = Label.new()
    ui_castle.add_theme_font_size_override("font_size", 19)
    vbox.add_child(ui_castle)
    ui_wave = Label.new()
    ui_wave.add_theme_font_size_override("font_size", 18)
    vbox.add_child(ui_wave)

    wave_button = Button.new()
    wave_button.text = "Naechste Welle starten"
    wave_button.position = Vector2(1000, 24)
    wave_button.size = Vector2(250, 54)
    wave_button.pressed.connect(_start_wave)
    layer.add_child(wave_button)

    ui_message = Label.new()
    ui_message.position = Vector2(320, 24)
    ui_message.size = Vector2(650, 46)
    ui_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    ui_message.add_theme_font_size_override("font_size", 18)
    layer.add_child(ui_message)

    var controls := Label.new()
    controls.text = "WASD / Pfeile: Held bewegen | Bauplatz anklicken: Turm | Turm anklicken: Upgrade | Leertaste: Welle"
    controls.position = Vector2(18, 675)
    controls.size = Vector2(1200, 30)
    controls.add_theme_font_size_override("font_size", 15)
    layer.add_child(controls)

func _refresh_ui() -> void:
    if ui_gold == null:
        return
    ui_gold.text = "Gold: %d" % gold
    ui_castle.text = "Burg: %d / 20" % castle_hp
    ui_wave.text = "Welle: %d" % wave
    if message_timer > 0.0:
        ui_message.text = message
    else:
        ui_message.text = "Held greift Gegner im goldenen Kreis automatisch an."
    wave_button.disabled = wave_active or game_over

func _start_wave() -> void:
    if wave_active or game_over:
        return
    wave += 1
    remaining_to_spawn = 5 + wave * 2
    spawn_timer = 0.2
    wave_active = true
    _set_message("Welle %d beginnt!" % wave)

func _set_message(text: String) -> void:
    message = text
    message_timer = 3.5

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_SPACE:
            _start_wave()
        elif event.keycode == KEY_R and game_over:
            get_tree().reload_current_scene()
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_world_click(event.position)

func _handle_world_click(screen_pos: Vector2) -> void:
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        return
    var origin := camera.project_ray_origin(screen_pos)
    var direction := camera.project_ray_normal(screen_pos)
    var plane := Plane(Vector3.UP, 0.0)
    var hit = plane.intersects_ray(origin, direction)
    if hit == null:
        return
    var p: Vector3 = hit
    # Upgrade existing tower first
    for i in range(towers.size()):
        if Vector2(towers[i]["position"].x - p.x, towers[i]["position"].z - p.z).length() < 0.9:
            var level := int(towers[i]["level"])
            var cost := 50 * level
            if level >= 3:
                _set_message("Dieser Turm ist bereits auf Stufe 3.")
            elif gold >= cost:
                gold -= cost
                level += 1
                towers[i]["level"] = level
                towers[i]["model"].queue_free()
                towers[i]["model"] = _build_tower_model(towers[i]["position"], level)
                towers[i]["range"] = 5.2 + level * 0.6
                _set_message("Turm auf Stufe %d verbessert!" % level)
            else:
                _set_message("Nicht genug Gold. Upgrade kostet %d." % cost)
            return
    # Build on nearest open pad
    for slot in BUILD_SLOTS:
        if Vector2(slot.x - p.x, slot.z - p.z).length() < 0.85:
            for t in towers:
                if Vector2(t["position"].x - slot.x, t["position"].z - slot.z).length() < 0.1:
                    _set_message("Hier steht bereits ein Turm. Klicke ihn zum Aufwerten.")
                    return
            if gold < 60:
                _set_message("Ein Turm kostet 60 Gold.")
                return
            gold -= 60
            var model := _build_tower_model(slot, 1)
            towers.append({"position": slot, "level": 1, "range": 5.8, "cooldown": 0.2, "model": model})
            _set_message("Bogenschuetzen-Turm gebaut!")
            return

func _mat(color: String, roughness := 0.9) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(color)
    m.roughness = roughness
    return m

func _mat_alpha(color: String, alpha: float, unshaded := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(color, alpha)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
    return m

func _box(size: Vector3, color: String) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    n.mesh = mesh
    n.material_override = _mat(color)
    return n

func _sphere(size: Vector3, color: String) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    n.mesh = mesh
    n.scale = size
    n.material_override = _mat(color)
    return n

func _cylinder(radius: float, height: float, color: String) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    n.mesh = mesh
    n.material_override = _mat(color)
    return n

func _cone(radius: float, height: float, color: String) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.0
    mesh.bottom_radius = radius
    mesh.height = height
    n.mesh = mesh
    n.material_override = _mat(color)
    return n

func _torus(radius: float, thickness: float, color: String) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var mesh := TorusMesh.new()
    mesh.inner_radius = radius - thickness
    mesh.outer_radius = radius
    n.mesh = mesh
    n.material_override = _mat(color)
    return n

func _label_3d(text: String, offset: Vector3, scale_value: float) -> Label3D:
    var label := Label3D.new()
    label.text = text
    label.position = offset
    label.font_size = 48
    label.pixel_size = 0.01 * scale_value
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.modulate = Color.WHITE
    return label
