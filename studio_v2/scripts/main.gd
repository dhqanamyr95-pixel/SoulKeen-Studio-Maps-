extends Control

const BG := Color("#080d16")
const PANEL := Color("#101a29")
const PANEL2 := Color("#142236")
const LINE := Color("#263b54")
const ACCENT := Color("#36d6e7")
const TEXT := Color("#e8f1fb")
const MUTED := Color("#8296ad")
const PROJECT_DIR := "user://projects"

var viewport: SubViewport
var viewport_container: SubViewportContainer
var camera: Camera3D
var object_root: Node3D
var inspector_label: Label
var status_label: Label
var project_name_edit: LineEdit
var selected_object: MeshInstance3D
var active_tool := "Select"
var current_project_name := "Untitled Project"
var current_project_path := ""
var object_serial := 0
var touch_points: Dictionary = {}
var last_touch_position := Vector2.ZERO
var last_pinch_distance := 0.0
var drag_object := false

func _ready() -> void:
    get_viewport().size_changed.connect(_on_window_resized)
    _enter_fullscreen()
    _show_home()

func _enter_fullscreen() -> void:
    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _clear_ui() -> void:
    for child in get_children():
        child.queue_free()

func _show_home() -> void:
    _clear_ui()
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    var header := _panel(PANEL, 68)
    root.add_child(header)
    var head := _row(header)
    var brand := _label("◈  SOULKEEN STUDIO", 22, ACCENT)
    brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(brand)
    head.add_child(_label("3D CREATION ENVIRONMENT", 11, MUTED))

    var content := VBoxContainer.new()
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 16)
    content.add_theme_constant_override("margin_left", 24)
    content.add_theme_constant_override("margin_right", 24)
    content.add_theme_constant_override("margin_top", 22)
    root.add_child(content)

    content.add_child(_label("PROJECT HOME", 13, ACCENT))
    content.add_child(_label("Create something extraordinary.", 25, TEXT))
    content.add_child(_label("Your projects are saved locally on this device.", 13, MUTED))

    var create_card := _panel(PANEL2, 112)
    content.add_child(create_card)
    var create_col := VBoxContainer.new()
    create_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    create_col.add_theme_constant_override("separation", 8)
    create_card.add_child(create_col)
    project_name_edit = LineEdit.new()
    project_name_edit.placeholder_text = "Project name"
    project_name_edit.text = "My First Project"
    project_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    create_col.add_child(project_name_edit)
    create_col.add_child(_button("＋  CREATE NEW PROJECT", "Create Project"))

    content.add_child(_label("RECENT PROJECTS", 13, ACCENT))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_child(scroll)
    var project_list := VBoxContainer.new()
    project_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    project_list.add_theme_constant_override("separation", 8)
    scroll.add_child(project_list)
    _populate_project_list(project_list)

    var footer := _panel(PANEL, 42)
    root.add_child(footer)
    var foot := _row(footer)
    foot.add_child(_label("SOULKEEN STUDIO  •  ANDROID", 10, MUTED))
    foot.add_spacer(false)
    foot.add_child(_label("LOCAL PROJECT STORAGE ENABLED", 10, ACCENT))

func _populate_project_list(list: VBoxContainer) -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROJECT_DIR))
    var dir := DirAccess.open(PROJECT_DIR)
    var found := false
    if dir:
        dir.list_dir_begin()
        var file := dir.get_next()
        while file != "":
            if not dir.current_is_dir() and file.ends_with(".json"):
                found = true
                var project_title := file.trim_suffix(".json").replace("_", " ")
                var card := _panel(PANEL, 58)
                list.add_child(card)
                var row := _row(card)
                var title := _label("▣  " + project_title, 15, TEXT)
                title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
                row.add_child(title)
                row.add_child(_button("OPEN", "Open:" + PROJECT_DIR + "/" + file))
                row.add_child(_button("DELETE", "DeleteProject:" + PROJECT_DIR + "/" + file))
            file = dir.get_next()
        dir.list_dir_end()
    if not found:
        list.add_child(_label("No projects yet. Create your first project above.", 13, MUTED))

func _build_workspace() -> void:
    _clear_ui()
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    var header := _panel(PANEL, 52)
    root.add_child(header)
    var head := _row(header)
    head.add_child(_button("⌂", "Home"))
    var title := _label("SOULKEEN  /  " + current_project_name, 15, ACCENT)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(title)
    head.add_child(_button("SAVE", "Save"))
    head.add_child(_button("＋", "AddMenu"))

    var toolbar := _panel(PANEL2, 44)
    root.add_child(toolbar)
    var actions := _row(toolbar)
    actions.add_child(_button("CUBE", "AddCube"))
    actions.add_child(_button("SPHERE", "AddSphere"))
    actions.add_child(_button("CYLINDER", "AddCylinder"))
    actions.add_child(_button("PLANE", "AddPlane"))
    actions.add_child(_button("DUPLICATE", "Duplicate"))
    actions.add_child(_button("DELETE", "Delete"))

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 0)
    root.add_child(body)

    var tool_panel := _panel(PANEL, -1)
    tool_panel.custom_minimum_size.x = 58
    body.add_child(tool_panel)
    var tool_col := VBoxContainer.new()
    tool_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    tool_col.add_theme_constant_override("separation", 6)
    tool_panel.add_child(tool_col)
    tool_col.add_child(_tool_button("↖", "Select"))
    tool_col.add_child(_tool_button("✥", "Move"))
    tool_col.add_child(_tool_button("⟳", "Rotate"))
    tool_col.add_child(_tool_button("▣", "Scale"))
    tool_col.add_spacer(false)
    tool_col.add_child(_label("TOOLS", 9, MUTED))

    var view_frame := PanelContainer.new()
    view_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    view_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
    view_frame.add_theme_stylebox_override("panel", _style(BG, LINE, 1))
    body.add_child(view_frame)
    viewport_container = SubViewportContainer.new()
    viewport_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    viewport_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
    viewport_container.stretch = true
    viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
    viewport_container.gui_input.connect(_on_viewport_input)
    view_frame.add_child(viewport_container)

    viewport = SubViewport.new()
    viewport.size = Vector2i(720, 1280)
    viewport.handle_input_locally = false
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    viewport_container.add_child(viewport)
    _create_3d_scene()

    var inspector := _panel(PANEL, -1)
    inspector.custom_minimum_size.x = 170
    body.add_child(inspector)
    var insp := VBoxContainer.new()
    insp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    insp.add_theme_constant_override("separation", 7)
    inspector.add_child(insp)
    insp.add_child(_label("INSPECTOR", 12, ACCENT))
    insp.add_child(HSeparator.new())
    inspector_label = _label("Select an object", 11, MUTED)
    inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    insp.add_child(inspector_label)
    insp.add_child(_label("TRANSFORM", 11, ACCENT))
    insp.add_child(_button("X −", "NudgeXMinus"))
    insp.add_child(_button("X +", "NudgeXPlus"))
    insp.add_child(_button("Y −", "NudgeYMinus"))
    insp.add_child(_button("Y +", "NudgeYPlus"))
    insp.add_child(_button("Z −", "NudgeZMinus"))
    insp.add_child(_button("Z +", "NudgeZPlus"))
    insp.add_child(_button("RESET TRANSFORM", "ResetTransform"))
    insp.add_spacer(false)
    insp.add_child(_label("SCENE OBJECTS", 11, ACCENT))
    insp.add_child(_button("SELECT NEXT", "SelectNext"))

    var footer := _panel(PANEL, 36)
    root.add_child(footer)
    var foot := _row(footer)
    status_label = _label("READY  •  DRAG TO ORBIT CAMERA", 10, ACCENT)
    status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    foot.add_child(status_label)
    foot.add_child(_label("TOUCH VIEWPORT TO CONTROL", 9, MUTED))

func _create_3d_scene() -> void:
    var scene := Node3D.new()
    viewport.add_child(scene)
    var world_env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#080d16")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#8da8c5")
    environment.ambient_light_energy = 0.55
    world_env.environment = environment
    scene.add_child(world_env)

    camera = Camera3D.new()
    camera.position = Vector3(6, 5, 8)
    camera.look_at(Vector3.ZERO)
    camera.current = true
    scene.add_child(camera)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-48, -32, 0)
    light.light_energy = 1.7
    scene.add_child(light)

    object_root = Node3D.new()
    scene.add_child(object_root)
    _add_grid(scene)

func _add_grid(parent: Node3D) -> void:
    var grid := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(30, 30)
    grid.mesh = plane
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#111d2b")
    material.roughness = 1.0
    grid.material_override = material
    grid.position.y = -1.05
    parent.add_child(grid)

func _make_mesh(kind: String) -> Mesh:
    match kind:
        "Cube":
            return BoxMesh.new()
        "Sphere":
            var sphere := SphereMesh.new()
            sphere.radius = 0.8
            sphere.height = 1.6
            return sphere
        "Cylinder":
            return CylinderMesh.new()
        "Plane":
            var plane := BoxMesh.new()
            plane.size = Vector3(2, 0.08, 2)
            return plane
    return BoxMesh.new()

func _add_object(kind: String) -> void:
    if not is_instance_valid(object_root):
        return
    var item := MeshInstance3D.new()
    item.mesh = _make_mesh(kind)
    item.name = "%s_%03d" % [kind, object_serial + 1]
    var material := StandardMaterial3D.new()
    material.albedo_color = ACCENT if kind == "Cube" else Color("#a78bfa")
    material.metallic = 0.18
    material.roughness = 0.38
    item.material_override = material
    item.position = Vector3(float(object_serial % 4) * 1.4 - 2.1, 0, 0)
    object_root.add_child(item)

    var body := StaticBody3D.new()
    body.name = "PickBody"
    body.input_ray_pickable = true
    var collision := CollisionShape3D.new()
    if kind == "Sphere":
        var shape := SphereShape3D.new()
        shape.radius = 0.82
        collision.shape = shape
    elif kind == "Cylinder":
        var shape := CylinderShape3D.new()
        shape.radius = 0.55
        shape.height = 1.1
        collision.shape = shape
    else:
        var shape := BoxShape3D.new()
        shape.size = Vector3(1.05, 1.05, 1.05) if kind == "Cube" else Vector3(2, 0.12, 2)
        collision.shape = shape
    body.add_child(collision)
    item.add_child(body)

    object_serial += 1
    _select_object(item)
    _set_status(kind.to_upper() + " CREATED")

func _select_object(item: MeshInstance3D) -> void:
    selected_object = item
    _update_inspector()
    if is_instance_valid(item):
        _set_status("SELECTED: " + item.name)

func _update_inspector() -> void:
    if not is_instance_valid(inspector_label):
        return
    if is_instance_valid(selected_object):
        inspector_label.text = selected_object.name + "\n\nPOSITION\n" + str(selected_object.position) + "\n\nROTATION\n" + str(selected_object.rotation_degrees) + "\n\nSCALE\n" + str(selected_object.scale)
    else:
        inspector_label.text = "Select an object"

func _save_project() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROJECT_DIR))
    var safe_name := current_project_name.strip_edges().replace("/", "_").replace("\\", "_")
    if safe_name.is_empty():
        safe_name = "Untitled Project"
    current_project_path = PROJECT_DIR + "/" + safe_name.replace(" ", "_") + ".json"
    var objects: Array[Dictionary] = []
    for child in object_root.get_children():
        if child is MeshInstance3D:
            var kind := "Cube"
            if child.name.begins_with("Sphere"):
                kind = "Sphere"
            elif child.name.begins_with("Cylinder"):
                kind = "Cylinder"
            elif child.name.begins_with("Plane"):
                kind = "Plane"
            objects.append({
                "type": kind,
                "name": child.name,
                "position": [child.position.x, child.position.y, child.position.z],
                "rotation": [child.rotation_degrees.x, child.rotation_degrees.y, child.rotation_degrees.z],
                "scale": [child.scale.x, child.scale.y, child.scale.z]
            })
    var data := {"format": 1, "project_name": current_project_name, "objects": objects}
    var file := FileAccess.open(current_project_path, FileAccess.WRITE)
    if file == null:
        _set_status("SAVE FAILED: " + error_string(FileAccess.get_open_error()))
        return
    file.store_string(JSON.stringify(data, "\t"))
    file.close()
    _set_status("PROJECT SAVED LOCALLY  •  " + current_project_path)

func _load_project(path: String) -> void:
    if not FileAccess.file_exists(path):
        _set_status("PROJECT FILE NOT FOUND")
        return
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
    if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("objects"):
        _set_status("INVALID PROJECT FILE")
        return
    current_project_name = str(parsed.get("project_name", "Untitled Project"))
    current_project_path = path
    for child in object_root.get_children():
        child.queue_free()
    selected_object = null
    object_serial = 0
    for entry in parsed.objects:
        var kind := str(entry.get("type", "Cube"))
        _add_object(kind)
        var item := selected_object
        item.name = str(entry.get("name", item.name))
        var p: Array = entry.get("position", [0, 0, 0])
        var r: Array = entry.get("rotation", [0, 0, 0])
        var s: Array = entry.get("scale", [1, 1, 1])
        item.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
        item.rotation_degrees = Vector3(float(r[0]), float(r[1]), float(r[2]))
        item.scale = Vector3(float(s[0]), float(s[1]), float(s[2]))
    _update_inspector()
    _set_status("PROJECT OPENED  •  " + current_project_name)

func _on_action(action: String) -> void:
    if action.begins_with("Tool:"):
        active_tool = action.trim_prefix("Tool:")
        _set_status("ACTIVE TOOL: " + active_tool.to_upper())
        return
    match action:
        "Home":
            _show_home()
        "Create Project":
            current_project_name = project_name_edit.text.strip_edges()
            if current_project_name.is_empty():
                current_project_name = "My Project"
            _build_workspace()
            _add_object("Cube")
            _save_project()
        "Save":
            _save_project()
        "AddCube":
            _add_object("Cube")
        "AddSphere":
            _add_object("Sphere")
        "AddCylinder":
            _add_object("Cylinder")
        "AddPlane":
            _add_object("Plane")
        "Duplicate":
            if is_instance_valid(selected_object):
                var source := selected_object
                var kind := "Cube"
                if source.name.begins_with("Sphere"):
                    kind = "Sphere"
                elif source.name.begins_with("Cylinder"):
                    kind = "Cylinder"
                elif source.name.begins_with("Plane"):
                    kind = "Plane"
                _add_object(kind)
                selected_object.position = source.position + Vector3(0.5, 0.5, 0.5)
                selected_object.rotation_degrees = source.rotation_degrees
                selected_object.scale = source.scale
                _update_inspector()
        "Delete":
            if is_instance_valid(selected_object):
                selected_object.queue_free()
                selected_object = null
                _update_inspector()
                _set_status("OBJECT DELETED")
        "ResetTransform":
            if is_instance_valid(selected_object):
                selected_object.position = Vector3.ZERO
                selected_object.rotation_degrees = Vector3.ZERO
                selected_object.scale = Vector3.ONE
                _update_inspector()
        "NudgeXMinus", "NudgeXPlus", "NudgeYMinus", "NudgeYPlus", "NudgeZMinus", "NudgeZPlus":
            _nudge_object(action)
        "SelectNext":
            _select_next_object()
        "AddMenu":
            _set_status("USE THE CREATE BUTTONS TO ADD OBJECTS")
        _:
            if action.begins_with("Open:"):
                _build_workspace()
                _load_project(action.trim_prefix("Open:"))
            elif action.begins_with("DeleteProject:"):
                var path := action.trim_prefix("DeleteProject:")
                DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
                _show_home()

func _nudge_object(action: String) -> void:
    if not is_instance_valid(selected_object):
        _set_status("SELECT AN OBJECT FIRST")
        return
    var delta := Vector3.ZERO
    match action:
        "NudgeXMinus": delta.x = -0.1
        "NudgeXPlus": delta.x = 0.1
        "NudgeYMinus": delta.y = -0.1
        "NudgeYPlus": delta.y = 0.1
        "NudgeZMinus": delta.z = -0.1
        "NudgeZPlus": delta.z = 0.1
    selected_object.position += delta
    _update_inspector()

func _select_next_object() -> void:
    if object_root.get_child_count() == 0:
        return
    var index := 0
    if is_instance_valid(selected_object):
        index = (selected_object.get_index() + 1) % object_root.get_child_count()
    var candidate := object_root.get_child(index) as MeshInstance3D
    if is_instance_valid(candidate):
        _select_object(candidate)

func _on_viewport_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            last_touch_position = event.position
            if touch_points.size() == 2:
                var points: Array = touch_points.values()
                last_pinch_distance = points[0].distance_to(points[1])
            drag_object = false
            if active_tool == "Select":
                _pick_object(event.position)
        else:
            touch_points.erase(event.index)
            drag_object = false
    elif event is InputEventScreenDrag:
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var values: Array = touch_points.values()
            var first_point: Vector2 = values[0]
            var second_point: Vector2 = values[1]
            var distance: float = first_point.distance_to(second_point)
            var pinch_delta: float = distance - last_pinch_distance
            _zoom_camera(-pinch_delta * 0.012)
            last_pinch_distance = distance
        elif active_tool == "Move" and is_instance_valid(selected_object):
            selected_object.position.x += event.relative.x * 0.008
            selected_object.position.z += event.relative.y * 0.008
            _update_inspector()
        elif active_tool == "Rotate" and is_instance_valid(selected_object):
            selected_object.rotation_degrees.y += event.relative.x * 0.6
            selected_object.rotation_degrees.x += event.relative.y * 0.3
            _update_inspector()
        elif active_tool == "Scale" and is_instance_valid(selected_object):
            var factor: float = 1.0 + event.relative.x * 0.005
            selected_object.scale = (selected_object.scale * factor).clamp(Vector3.ONE * 0.05, Vector3.ONE * 20.0)
            _update_inspector()
        else:
            _orbit_camera(event.relative)

func _pick_object(screen_position: Vector2) -> void:
    var local_position := screen_position * Vector2(viewport.size) / viewport_container.size
    var ray_origin := camera.project_ray_origin(local_position)
    var ray_end := ray_origin + camera.project_ray_normal(local_position) * 1000.0
    var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
    var result := viewport.world_3d.direct_space_state.intersect_ray(query)
    if result and result.collider is StaticBody3D:
        var candidate := result.collider.get_parent() as MeshInstance3D
        if is_instance_valid(candidate):
            _select_object(candidate)
    else:
        _select_object(null)

func _orbit_camera(delta: Vector2) -> void:
    if not is_instance_valid(camera):
        return
    camera.position = camera.position.rotated(Vector3.UP, -delta.x * 0.008)
    camera.position = camera.position.rotated(camera.global_transform.basis.x.normalized(), -delta.y * 0.008)
    camera.look_at(Vector3.ZERO)

func _zoom_camera(amount: float) -> void:
    if not is_instance_valid(camera):
        return
    camera.position = camera.position.normalized() * clampf(camera.position.length() + amount, 2.5, 35.0)
    camera.look_at(Vector3.ZERO)

func _tool_button(glyph: String, tool: String) -> Button:
    var button := _button(glyph, "Tool:" + tool)
    button.custom_minimum_size = Vector2(48, 48)
    button.tooltip_text = tool
    return button

func _button(caption: String, action: String) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(42, 34)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 11)
    button.add_theme_color_override("font_color", TEXT)
    button.add_theme_color_override("font_hover_color", ACCENT)
    button.add_theme_stylebox_override("normal", _style(PANEL2, LINE, 1))
    button.add_theme_stylebox_override("hover", _style(Color("#1b3549"), ACCENT, 1))
    button.add_theme_stylebox_override("pressed", _style(Color("#183c4b"), ACCENT, 1))
    button.pressed.connect(_on_action.bind(action))
    return button

func _row(parent: Control) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    row.add_theme_constant_override("separation", 7)
    parent.add_child(row)
    return row

func _panel(color: Color, height: float) -> PanelContainer:
    var panel := PanelContainer.new()
    if height > 0:
        panel.custom_minimum_size.y = height
    panel.add_theme_stylebox_override("panel", _style(color, LINE, 1))
    return panel

func _label(value: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    return label

func _style(color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = border_color
    style.set_border_width_all(border_width)
    style.set_corner_radius_all(4)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 5
    style.content_margin_bottom = 5
    return style

func _set_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message

func _on_window_resized() -> void:
    if is_instance_valid(viewport):
        viewport.size = Vector2i(maxi(360, int(get_viewport_rect().size.x)), maxi(640, int(get_viewport_rect().size.y)))
