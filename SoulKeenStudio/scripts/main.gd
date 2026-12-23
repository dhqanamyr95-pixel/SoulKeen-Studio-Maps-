extends Node3D

const GRID_SIZE := 65
const WORLD_SIZE := 64.0
const SAVE_PATH := "user://soulkeen_project.json"

var heights := PackedFloat32Array()
var terrain_mesh_instance: MeshInstance3D
var terrain_material: StandardMaterial3D
var world_root: Node3D
var vehicle_root: Node3D
var wheel_nodes: Array[MeshInstance3D] = []
var camera: Camera3D
var mode := "MAP"
var tool := "RAISE"
var brush_size := 4.0
var brush_strength := 1.0
var dragging := false
var last_touch := Vector2.ZERO
var status_label: Label
var object_count := 0
var terrain_dirty := false
var yaw := 0.7
var pitch := -0.65
var distance := 78.0
var target := Vector3(0, 0, 0)
var ui_root: Control
var terrain_history: Array[PackedFloat32Array] = []
var history_cursor := -1
const HISTORY_LIMIT := 24

func _ready() -> void:
	heights.resize(GRID_SIZE * GRID_SIZE)
	for z in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var wx := (float(x) / float(GRID_SIZE - 1) - 0.5) * WORLD_SIZE
			var wz := (float(z) / float(GRID_SIZE - 1) - 0.5) * WORLD_SIZE
			heights[z * GRID_SIZE + x] = 0.0
			if abs(wx) < 0.01 and abs(wz) < 0.01:
				heights[z * GRID_SIZE + x] = 0.0
	_build_world()
	_build_camera()
	_build_ui()
	_rebuild_terrain()
	_record_terrain_history()
	_set_status("آماده | پروژه سه‌بعدی جدید")
	_update_camera()

func _build_world() -> void:
	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.76)
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	world_root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	world_root.add_child(sun)
	terrain_material = StandardMaterial3D.new()
	terrain_material.albedo_color = Color(0.29, 0.39, 0.31)
	terrain_material.roughness = 1.0
	terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain_mesh_instance = MeshInstance3D.new()
	terrain_mesh_instance.name = "EditableTerrain"
	terrain_mesh_instance.material_override = terrain_material
	world_root.add_child(terrain_mesh_instance)
	var grid := MeshInstance3D.new()
	var grid_mesh := ImmediateMesh.new()
	grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-32, 33, 2):
		grid_mesh.surface_add_vertex(Vector3(float(i), 0.025, -32))
		grid_mesh.surface_add_vertex(Vector3(float(i), 0.025, 32))
		grid_mesh.surface_add_vertex(Vector3(-32, 0.025, float(i)))
		grid_mesh.surface_add_vertex(Vector3(32, 0.025, float(i)))
	grid_mesh.surface_end()
	grid.mesh = grid_mesh
	var grid_mat := StandardMaterial3D.new()
	grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_mat.albedo_color = Color(0.12, 0.18, 0.2, 0.48)
	grid_mat.no_depth_test = false
	grid.material_override = grid_mat
	world_root.add_child(grid)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "EditorCamera"
	camera.current = true
	camera.fov = 55.0
	add_child(camera)

func _build_ui() -> void:
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(ui_root)
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 62
	top.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.04, 0.065, 0.96)))
	ui_root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.add_theme_constant_override("margin_left", 14)
	top_row.add_theme_constant_override("margin_right", 14)
	top.add_child(top_row)
	var brand := Label.new()
	brand.text = "SOULKEEN  /  STUDIO"
	brand.add_theme_font_size_override("font_size", 19)
	brand.add_theme_color_override("font_color", Color(0.38, 0.82, 1.0))
	top_row.add_child(brand)
	top_row.add_child(_make_button("MAP STUDIO", _switch_map))
	top_row.add_child(_make_button("VEHICLE STUDIO", _switch_vehicle))
	top_row.add_child(_make_button("SAVE", _save_project))
	top_row.add_child(_make_button("LOAD", _load_project))
	top_row.add_child(_make_button("EXPORT GLB", _export_scene))
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -112
	bottom.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.04, 0.065, 0.96)))
	ui_root.add_child(bottom)
	var bottom_col := VBoxContainer.new()
	bottom_col.add_theme_constant_override("separation", 7)
	bottom.add_child(bottom_col)
	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 7)
	bottom_col.add_child(tool_row)
	for item in ["RAISE", "LOWER", "SMOOTH", "FLATTEN", "WATER", "TREE", "ROCK", "ROAD"]:
		tool_row.add_child(_make_button(item, _select_tool.bind(item)))
	var material_picker := OptionButton.new()
	material_picker.add_item("Grass")
	material_picker.add_item("Forest Floor")
	material_picker.add_item("Dry Soil")
	material_picker.add_item("Wet Mud")
	material_picker.add_item("Granite")
	material_picker.add_item("Limestone")
	material_picker.add_item("Asphalt")
	material_picker.add_item("Concrete")
	material_picker.add_item("Sand")
	material_picker.add_item("Red Brick")
	material_picker.item_selected.connect(_on_material_selected)
	tool_row.add_child(material_picker)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	bottom_col.add_child(action_row)
	action_row.add_child(_make_button("Brush −", _change_brush.bind(-1.0)))
	action_row.add_child(_make_button("Brush +", _change_brush.bind(1.0)))
	action_row.add_child(_make_button("UNDO", _undo_terrain))
	action_row.add_child(_make_button("REDO", _redo_terrain))
	action_row.add_child(_make_button("Generate Hills", _generate_hills))
	action_row.add_child(_make_button("Clear Objects", _clear_objects))
	status_label = Label.new()
	status_label.text = "Starting..."
	status_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.86))
	status_label.add_theme_font_size_override("font_size", 13)
	bottom_col.add_child(status_label)

func _panel_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = Color(0.12, 0.28, 0.38, 0.9)
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _make_button(caption: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.075, 0.12, 0.17, 1)
	normal.border_color = Color(0.15, 0.34, 0.45, 1)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.1, 0.22, 0.29, 1)))
	b.pressed.connect(callback)
	return b

func _on_material_selected(index: int) -> void:
	var material_names := ["grass", "forest_floor", "dry_soil", "wet_mud", "granite", "limestone", "asphalt", "concrete", "sand", "red_brick"]
	if index < 0 or index >= material_names.size():
		return
	var folder := "res://assets/materials/" + material_names[index] + "/"
	var albedo := load(folder + "albedo.png") as Texture2D
	var normal := load(folder + "normal.png") as Texture2D
	if albedo == null or normal == null:
		_set_status("بافت متریال پیدا نشد: " + material_names[index])
		return
	terrain_material.albedo_texture = albedo
	terrain_material.normal_enabled = true
	terrain_material.normal_texture = normal
	terrain_material.roughness = 0.88
	_set_status("متریال زمین فعال شد: " + material_names[index])

func _switch_map() -> void:
	mode = "MAP"
	_set_status("Map Studio | ابزار فعال: " + tool)

func _switch_vehicle() -> void:
	mode = "VEHICLE"
	if vehicle_root == null:
		_create_vehicle()
	_set_status("Vehicle Studio | مدل خودروی قابل ویرایش ساخته شد")

func _select_tool(name: String) -> void:
	tool = name
	if name == "WATER":
		_add_water()
	elif name == "TREE":
		_add_prop("TREE")
	elif name == "ROCK":
		_add_prop("ROCK")
	elif name == "ROAD":
		_add_road()
	_set_status("ابزار انتخاب‌شده: " + name)

func _change_brush(amount: float) -> void:
	brush_size = clampf(brush_size + amount, 1.0, 14.0)
	_set_status("اندازه قلم: %.1f" % brush_size)

func _rebuild_terrain() -> void:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var uvs := PackedVector2Array()
	for z in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var px := (float(x) / float(GRID_SIZE - 1) - 0.5) * WORLD_SIZE
			var pz := (float(z) / float(GRID_SIZE - 1) - 0.5) * WORLD_SIZE
			vertices.append(Vector3(px, heights[z * GRID_SIZE + x], pz))
			uvs.append(Vector2(float(x) / 8.0, float(z) / 8.0))
	for z in range(GRID_SIZE - 1):
		for x in range(GRID_SIZE - 1):
			var a := z * GRID_SIZE + x
			var b := a + 1
			var c := a + GRID_SIZE
			var d := c + 1
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain_mesh_instance.mesh = mesh
	terrain_dirty = false

func _generate_hills() -> void:
	_record_terrain_history()
	for z in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var px := (float(x) / float(GRID_SIZE - 1) - 0.5) * WORLD_SIZE
			var pz := (float(z) / float(GRID_SIZE - 1) - 0.5) * WORLD_SIZE
			var h1 := 4.5 * exp(-((px - 10.0) ** 2 + (pz + 5.0) ** 2) / 100.0)
			var h2 := 2.8 * exp(-((px + 13.0) ** 2 + (pz - 12.0) ** 2) / 55.0)
			var noise := sin(px * 0.32) * cos(pz * 0.27) * 0.35
			heights[z * GRID_SIZE + x] = h1 + h2 + noise
	_rebuild_terrain()
	_set_status("تپه‌ها و ناهمواری‌های اولیه تولید شدند")

func _sculpt_at(point: Vector3) -> void:
	_record_terrain_history()
	var radius := brush_size
	var gx := int(round((point.x / WORLD_SIZE + 0.5) * float(GRID_SIZE - 1)))
	var gz := int(round((point.z / WORLD_SIZE + 0.5) * float(GRID_SIZE - 1)))
	var cells := radius / WORLD_SIZE * float(GRID_SIZE - 1)
	for z in range(maxi(0, gz - int(cells)), mini(GRID_SIZE, gz + int(cells) + 1)):
		for x in range(maxi(0, gx - int(cells)), mini(GRID_SIZE, gx + int(cells) + 1)):
			var dx := float(x - gx)
			var dz := float(z - gz)
			var d := sqrt(dx * dx + dz * dz)
			if d > cells:
				continue
			var falloff := 1.0 - smoothstep(0.0, maxf(cells, 0.01), d)
			var idx := z * GRID_SIZE + x
			match tool:
				"RAISE": heights[idx] += falloff * 0.18 * brush_strength
				"LOWER": heights[idx] -= falloff * 0.18 * brush_strength
				"FLATTEN": heights[idx] = lerpf(heights[idx], point.y, falloff * 0.25)
				"SMOOTH":
					var total := 0.0
					var count := 0
					for oz in range(maxi(0, z - 1), mini(GRID_SIZE, z + 2)):
						for ox in range(maxi(0, x - 1), mini(GRID_SIZE, x + 2)):
							total += heights[oz * GRID_SIZE + ox]
							count += 1
					heights[idx] = lerpf(heights[idx], total / float(count), falloff * 0.35)
	_rebuild_terrain()

func _record_terrain_history() -> void:
	if history_cursor >= 0 and history_cursor < terrain_history.size() - 1:
		terrain_history = terrain_history.slice(0, history_cursor + 1)
	terrain_history.append(heights.duplicate())
	if terrain_history.size() > HISTORY_LIMIT:
		terrain_history.pop_front()
	history_cursor = terrain_history.size() - 1

func _undo_terrain() -> void:
	if history_cursor <= 0:
		_set_status("Undo: تغییر قبلی وجود ندارد")
		return
	history_cursor -= 1
	heights = terrain_history[history_cursor].duplicate()
	_rebuild_terrain()
	_set_status("Undo انجام شد | مرحله %d" % history_cursor)

func _redo_terrain() -> void:
	if history_cursor >= terrain_history.size() - 1:
		_set_status("Redo: تغییر بعدی وجود ندارد")
		return
	history_cursor += 1
	heights = terrain_history[history_cursor].duplicate()
	_rebuild_terrain()
	_set_status("Redo انجام شد | مرحله %d" % history_cursor)

func _screen_to_ground(pos: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pos)
	var direction := camera.project_ray_normal(pos)
	var plane := Plane(Vector3.UP, 0.0)
	var hit = plane.intersects_ray(origin, direction)
	if hit == null:
		return Vector3(9999, 0, 9999)
	return hit

func _input(event: InputEvent) -> void:
	if mode != "MAP":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.position.y > 70 and event.position.y < get_viewport().get_visible_rect().size.y - 120:
			dragging = true
			var p := _screen_to_ground(event.position)
			if abs(p.x) < WORLD_SIZE * 0.5 and abs(p.z) < WORLD_SIZE * 0.5:
				_sculpt_at(p)
		else:
			dragging = false
	elif event is InputEventMouseMotion and dragging:
		var p := _screen_to_ground(event.position)
		if abs(p.x) < WORLD_SIZE * 0.5 and abs(p.z) < WORLD_SIZE * 0.5:
			_sculpt_at(p)
	elif event is InputEventScreenTouch:
		if event.pressed:
			last_touch = event.position
			if event.position.y > 70 and event.position.y < get_viewport().get_visible_rect().size.y - 120:
				var p := _screen_to_ground(event.position)
				if abs(p.x) < WORLD_SIZE * 0.5 and abs(p.z) < WORLD_SIZE * 0.5:
					_sculpt_at(p)
	elif event is InputEventScreenDrag:
		var p := _screen_to_ground(event.position)
		if abs(p.x) < WORLD_SIZE * 0.5 and abs(p.z) < WORLD_SIZE * 0.5:
			_sculpt_at(p)

func _create_vehicle() -> void:
	vehicle_root = Node3D.new()
	vehicle_root.name = "Vehicle_01"
	world_root.add_child(vehicle_root)
	var body_mat := _material(Color(0.72, 0.12, 0.08), 0.28, 0.55)
	var glass_mat := _material(Color(0.06, 0.15, 0.2), 0.15, 0.3)
	var tire_mat := _material(Color(0.018, 0.022, 0.027), 0.95)
	var metal_mat := _material(Color(0.55, 0.6, 0.65), 0.25, 0.8)
	_add_box(vehicle_root, "Chassis", Vector3(3.8, 0.65, 1.8), Vector3(0, 1.05, 0), body_mat)
	_add_box(vehicle_root, "Cabin", Vector3(2.0, 0.95, 1.55), Vector3(-0.15, 1.78, 0), glass_mat)
	_add_box(vehicle_root, "Hood", Vector3(1.1, 0.18, 1.72), Vector3(1.35, 1.48, 0), body_mat)
	_add_box(vehicle_root, "FrontBumper", Vector3(0.18, 0.24, 1.9), Vector3(1.98, 0.82, 0), metal_mat)
	for x in [-1.25, 1.25]:
		for z in [-1.0, 1.0]:
			var wheel := _add_cylinder(vehicle_root, "Wheel", 0.48, 0.32, Vector3(x, 0.55, z), tire_mat)
			wheel.rotation_degrees.z = 90
			wheel_nodes.append(wheel)
			var hub := _add_cylinder(vehicle_root, "Hub", 0.2, 0.34, Vector3(x, 0.55, z), metal_mat)
			hub.rotation_degrees.z = 90
	_add_box(vehicle_root, "Headlight_L", Vector3(0.08, 0.2, 0.42), Vector3(2.09, 1.2, -0.58), _material(Color(0.9, 0.88, 0.65), 0.2, 0.2, true))
	_add_box(vehicle_root, "Headlight_R", Vector3(0.08, 0.2, 0.42), Vector3(2.09, 1.2, 0.58), _material(Color(0.9, 0.88, 0.65), 0.2, 0.2, true))
	vehicle_root.position = Vector3(0, 0, 0)

func _material(color: Color, rough: float, metallic: float, emission := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if emission:
		m.emission_enabled = true
		m.emission = color
	return m

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = mat
	parent.add_child(instance)
	return instance

func _add_cylinder(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = mat
	parent.add_child(instance)
	return instance

func _add_prop(kind: String) -> void:
	var p := Node3D.new()
	p.name = kind + "_" + str(object_count + 1)
	world_root.add_child(p)
	var x := randf_range(-18, 18)
	var z := randf_range(-18, 18)
	var y := _height_at(x, z)
	p.position = Vector3(x, y, z)
	if kind == "TREE":
		_add_cylinder(p, "Trunk", 0.22, 2.2, Vector3(0, 1.1, 0), _material(Color(0.25, 0.12, 0.055), 1, 0))
		var crown := MeshInstance3D.new()
		var cone := SphereMesh.new()
		cone.radius = 1.0
		cone.height = 2.2
		crown.mesh = cone
		crown.position.y = 2.45
		crown.scale = Vector3(1.0, 1.25, 1.0)
		crown.material_override = _material(Color(0.12, 0.34, 0.16), 1, 0)
		p.add_child(crown)
	else:
		var rock := MeshInstance3D.new()
		rock.mesh = SphereMesh.new()
		rock.scale = Vector3(1.2, 0.7, 0.9)
		rock.material_override = _material(Color(0.34, 0.36, 0.38), 1, 0)
		p.add_child(rock)
	object_count += 1
	_set_status("آبجکت اضافه شد | تعداد: %d" % object_count)

func _add_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "WaterPlane"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(18, 18)
	water.mesh = mesh
	water.position = Vector3(0, 0.35, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.36, 0.58, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.18
	water.material_override = mat
	world_root.add_child(water)
	_set_status("سطح آب به صحنه اضافه شد")

func _add_road() -> void:
	var road := MeshInstance3D.new()
	road.name = "RoadSegment"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(24, 0.12, 3.5)
	road.mesh = mesh
	road.position = Vector3(0, 0.12, 0)
	road.material_override = _material(Color(0.12, 0.13, 0.14), 0.95, 0)
	world_root.add_child(road)
	_set_status("قطعه جاده اضافه شد")

func _height_at(x: float, z: float) -> float:
	var gx := clampi(int(round((x / WORLD_SIZE + 0.5) * float(GRID_SIZE - 1))), 0, GRID_SIZE - 1)
	var gz := clampi(int(round((z / WORLD_SIZE + 0.5) * float(GRID_SIZE - 1))), 0, GRID_SIZE - 1)
	return heights[gz * GRID_SIZE + gx]

func _clear_objects() -> void:
	for child in world_root.get_children():
		if child != terrain_mesh_instance and child.name != "EditorCamera" and child is Node3D:
			if child.name.begins_with("TREE_") or child.name.begins_with("ROCK_") or child.name in ["WaterPlane", "RoadSegment"]:
				child.queue_free()
	object_count = 0
	_set_status("آبجکت‌های محیط پاک شدند")

func _save_project() -> void:
	var objects: Array[Dictionary] = []
	for child in world_root.get_children():
		if child is Node3D and (child.name.begins_with("TREE_") or child.name.begins_with("ROCK_") or child.name in ["WaterPlane", "RoadSegment"]):
			objects.append({"name": child.name, "position": [child.position.x, child.position.y, child.position.z]})
	var data := {"format": "SKMAP", "version": 1, "heights": Array(heights), "objects": objects, "mode": mode}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_set_status("خطا در ذخیره پروژه")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	_set_status("پروژه ذخیره شد: " + SAVE_PATH)

func _load_project() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_set_status("فایل ذخیره‌ای پیدا نشد")
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("heights"):
		_set_status("فایل پروژه معتبر نیست")
		return
	var values: Array = parsed["heights"]
	if values.size() != GRID_SIZE * GRID_SIZE:
		_set_status("ابعاد زمین با این نسخه سازگار نیست")
		return
	for i in range(values.size()):
		heights[i] = float(values[i])
	_rebuild_terrain()
	terrain_history.clear()
	history_cursor = -1
	_record_terrain_history()
	_set_status("ارتفاعات زمین بارگذاری شدند")

func _export_scene() -> void:
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var result := gltf.append_from_scene(self, state)
	if result != OK:
		_set_status("خطا در آماده‌سازی GLB: %s" % error_string(result))
		return
	var path := "user://SoulKeen_World.glb"
	result = gltf.write_to_filesystem(state, path)
	if result == OK:
		_set_status("خروجی GLB ساخته شد: " + path)
	else:
		_set_status("خطا در خروجی GLB: %s" % error_string(result))

func _update_camera() -> void:
	var offset := Vector3(cos(yaw) * cos(pitch), -sin(pitch), sin(yaw) * cos(pitch)) * distance
	camera.position = target + offset
	camera.look_at(target, Vector3.UP)

func _process(delta: float) -> void:
	if mode == "VEHICLE" and not wheel_nodes.is_empty():
		for wheel in wheel_nodes:
			wheel.rotate_object_local(Vector3.RIGHT, delta * 0.35)

func _set_status(message: String) -> void:
	if status_label != null:
		status_label.text = message
