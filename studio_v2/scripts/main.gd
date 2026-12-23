extends Control

const BG := Color("#080d16")
const PANEL := Color("#101a29")
const PANEL_2 := Color("#142236")
const LINE := Color("#263b54")
const ACCENT := Color("#36d6e7")
const TEXT := Color("#e8f1fb")
const MUTED := Color("#8296ad")

var viewport: SubViewport
var object_root: Node3D
var inspector_label: Label
var status_label: Label
var selected_object: MeshInstance3D
var object_count := 0
var active_tool := "Select"

func _ready() -> void:
    _build_interface()
    _create_viewport_scene()
    _set_status("SOULKEEN ENGINE READY  •  GL COMPATIBILITY")

func _build_interface() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    var header := _panel(PANEL, 54)
    root.add_child(header)
    var head_row := HBoxContainer.new()
    head_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    head_row.add_theme_constant_override("separation", 12)
    header.add_child(head_row)
    var brand := _label("◈  SOULKEEN  /  STUDIO", 19, ACCENT)
    brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head_row.add_child(brand)
    head_row.add_child(_label("WORKSPACE  •  UNTITLED PROJECT", 11, MUTED))
    head_row.add_child(_button("SAVE", "Save project"))
    head_row.add_child(_button("⋯", "More actions"))

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 0)
    root.add_child(body)

    var tools_panel := _panel(PANEL, -1)
    tools_panel.custom_minimum_size.x = 76
    body.add_child(tools_panel)
    var tools := VBoxContainer.new()
    tools.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    tools.add_theme_constant_override("separation", 7)
    tools_panel.add_child(tools)
    tools.add_child(_tool_button("↖", "Select"))
    tools.add_child(_tool_button("✥", "Move"))
    tools.add_child(_tool_button("⟳", "Rotate"))
    tools.add_child(_tool_button("▣", "Scale"))
    tools.add_child(_tool_button("✎", "Sculpt"))
    tools.add_child(_tool_button("◉", "Material"))
    tools.add_spacer(false)
    tools.add_child(_label("TOOLS", 9, MUTED))

    var center := VBoxContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center.size_flags_vertical = Control.SIZE_EXPAND_FILL
    center.add_theme_constant_override("separation", 0)
    body.add_child(center)

    var action_bar := _panel(PANEL_2, 44)
    center.add_child(action_bar)
    var actions := HBoxContainer.new()
    actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    actions.add_theme_constant_override("separation", 8)
    action_bar.add_child(actions)
    actions.add_child(_button("+ CUBE", "Add Cube"))
    actions.add_child(_button("+ SPHERE", "Add Sphere"))
    actions.add_child(_button("DELETE", "Delete Selected"))
    actions.add_spacer(false)
    actions.add_child(_label("PERSPECTIVE  |  3D VIEW", 10, MUTED))

    var view_frame := PanelContainer.new()
    view_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    view_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
    view_frame.add_theme_stylebox_override("panel", _style(BG, LINE, 1))
    center.add_child(view_frame)
    var view_stack := Control.new()
    view_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    view_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
    view_frame.add_child(view_stack)
    var sub_container := SubViewportContainer.new()
    sub_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    sub_container.stretch = true
    view_stack.add_child(sub_container)
    viewport = SubViewport.new()
    viewport.size = Vector2i(1280, 720)
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    sub_container.add_child(viewport)

    var inspector := _panel(PANEL, -1)
    inspector.custom_minimum_size.x = 210
    body.add_child(inspector)
    var insp_col := VBoxContainer.new()
    insp_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    insp_col.add_theme_constant_override("separation", 10)
    inspector.add_child(insp_col)
    insp_col.add_child(_label("INSPECTOR", 13, ACCENT))
    insp_col.add_child(HSeparator.new())
    inspector_label = _label("No object selected", 12, MUTED)
    inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    insp_col.add_child(inspector_label)
    insp_col.add_child(_label("SCENE CONTENTS", 11, ACCENT))
    insp_col.add_child(_button("Add Cube", "Add Cube"))
    insp_col.add_child(_button("Add Sphere", "Add Sphere"))
    insp_col.add_spacer(false)
    insp_col.add_child(_label("ENGINE  4.8", 10, MUTED))
    insp_col.add_child(_label("MOBILE PROFILE", 10, MUTED))

    var footer := _panel(PANEL, 42)
    root.add_child(footer)
    var foot_row := HBoxContainer.new()
    foot_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    footer.add_child(foot_row)
    status_label = _label("READY", 10, ACCENT)
    status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    foot_row.add_child(status_label)
    foot_row.add_child(_label("OBJECTS: 0", 10, MUTED))
    foot_row.add_child(_label("  TIMELINE  ▬▬▬▬▬▬▬▬▬▬▬", 10, MUTED))

func _create_viewport_scene() -> void:
    var world := World3D.new()
    viewport.world_3d = world
    var scene := Node3D.new()
    viewport.add_child(scene)
    var camera := Camera3D.new()
    camera.position = Vector3(5, 4, 7)
    camera.look_at(Vector3.ZERO)
    camera.current = true
    scene.add_child(camera)
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-48, -32, 0)
    light.light_energy = 1.5
    scene.add_child(light)
    var fill := OmniLight3D.new()
    fill.position = Vector3(-4, 2, 3)
    fill.light_energy = 0.7
    scene.add_child(fill)
    object_root = Node3D.new()
    scene.add_child(object_root)
    _add_grid(scene)
    _add_mesh("Cube", BoxMesh.new())

func _add_grid(parent: Node3D) -> void:
    var grid := MeshInstance3D.new()
    var mesh := PlaneMesh.new()
    mesh.size = Vector2(16, 16)
    grid.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("#101c2a")
    mat.roughness = 1.0
    grid.material_override = mat
    grid.position.y = -1.05
    parent.add_child(grid)

func _add_mesh(kind: String, mesh: Mesh) -> void:
    var item := MeshInstance3D.new()
    item.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("#35cbdc") if kind == "Cube" else Color("#a78bfa")
    mat.metallic = 0.22
    mat.roughness = 0.32
    item.material_override = mat
    item.position = Vector3(float(object_count % 3) * 1.4 - 1.4, 0, 0)
    item.name = "%s_%02d" % [kind, object_count + 1]
    object_root.add_child(item)
    selected_object = item
    object_count += 1
    _update_inspector()
    _set_status("%s CREATED" % kind.to_upper())

func _button(caption: String, action: String) -> Button:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(48, 34)
    b.add_theme_color_override("font_color", TEXT)
    b.add_theme_color_override("font_hover_color", ACCENT)
    b.add_theme_stylebox_override("normal", _style(PANEL_2, LINE, 1))
    b.add_theme_stylebox_override("hover", _style(Color("#1b3549"), ACCENT, 1))
    b.add_theme_stylebox_override("pressed", _style(Color("#183c4b"), ACCENT, 1))
    b.pressed.connect(_on_action.bind(action))
    return b

func _tool_button(glyph: String, tool: String) -> Button:
    var b := _button(glyph, "Tool:" + tool)
    b.custom_minimum_size = Vector2(54, 48)
    b.tooltip_text = tool
    return b

func _on_action(action: String) -> void:
    match action:
        "Add Cube":
            _add_mesh("Cube", BoxMesh.new())
        "Add Sphere":
            var sphere := SphereMesh.new()
            sphere.radius = 0.8
            sphere.height = 1.6
            _add_mesh("Sphere", sphere)
        "Delete Selected":
            if is_instance_valid(selected_object):
                selected_object.queue_free()
                selected_object = null
                object_count = maxi(0, object_count - 1)
                _update_inspector()
                _set_status("OBJECT DELETED")
        "Save project":
            _set_status("PROJECT SAVE SYSTEM WILL BE ADDED IN THE NEXT MILESTONE")
        _:
            if action.begins_with("Tool:"):
                active_tool = action.trim_prefix("Tool:")
                _set_status("ACTIVE TOOL: " + active_tool.to_upper())

func _update_inspector() -> void:
    if not is_instance_valid(inspector_label):
        return
    if is_instance_valid(selected_object):
        inspector_label.text = "OBJECT\n" + selected_object.name + "\n\nTYPE\nMeshInstance3D\n\nPOSITION\n" + str(selected_object.position)
    else:
        inspector_label.text = "No object selected"

func _set_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = "●  " + message

func _panel(color: Color, height: float) -> PanelContainer:
    var p := PanelContainer.new()
    if height > 0:
        p.custom_minimum_size.y = height
    p.add_theme_stylebox_override("panel", _style(color, LINE, 1))
    return p

func _label(value: String, size: int, color: Color) -> Label:
    var l := Label.new()
    l.text = value
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l

func _style(color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.border_color = border_color
    s.set_border_width_all(border_width)
    s.set_corner_radius_all(5)
    s.content_margin_left = 9
    s.content_margin_right = 9
    s.content_margin_top = 5
    s.content_margin_bottom = 5
    return s
