extends VBoxContainer

signal chosen(kind: int, pointer: Vector2)
const UI = preload("res://workshop/widgets.gd")
const Factory = preload("res://workshop/geometry_factory.gd")
const NAMES = ["球形目标","胶囊目标","玩家出生点"]
var tiles := []
var icons := []
var grid := GridContainer.new()

func build(factory):
    var targets := section("训练目标")
    var special := section("特殊对象")
    var fold := UI.button(self,"▾   基础几何体",toggle)
    fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
    add_child(grid)
    grid.columns = 2
    for i in 11:
        var tile := Button.new()
        var parent := grid if i<8 else targets if i==8 or i==9 else special
        parent.add_child(tile)
        tile.focus_mode = FOCUS_NONE
        tile.size_flags_horizontal = SIZE_EXPAND_FILL
        tile.custom_minimum_size = Vector2(82,78)
        tile.tooltip_text = (Factory.NAMES[i]+"   "+Factory.SIZES[i]+" m" if i<8 else NAMES[i-8])+"\n单击后放置，或拖入视口"
        for state in ["normal","hover","pressed"]:
            tile.add_theme_stylebox_override(state,UI.skin(Color({"normal":"1d334b","hover":"2d5472","pressed":"167698"}[state]),2,6))
        var viewport := SubViewport.new()
        viewport.size = Vector2i(152,96)
        viewport.own_world_3d = true
        viewport.transparent_bg = true
        viewport.msaa_3d = Viewport.MSAA_4X
        viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
        tile.add_child(viewport)
        var obj := MeshInstance3D.new()
        obj.mesh = factory.geometry(i if i<8 else 1 if i==8 else 4)
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color("98d8ff" if i<8 else "008cff" if i<10 else "ffbd55")
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        obj.material_override = mat
        viewport.add_child(obj)
        var light := DirectionalLight3D.new()
        light.rotation_degrees = Vector3(-54,-34,0)
        light.light_energy = 1.6
        viewport.add_child(light)
        var fill := DirectionalLight3D.new()
        fill.rotation_degrees = Vector3(-20,72,0)
        fill.light_energy = 0.45
        viewport.add_child(fill)
        var cam := Camera3D.new()
        viewport.add_child(cam)
        cam.projection = Camera3D.PROJECTION_ORTHOGONAL
        cam.size = [1.85,1.15,2.65,2.55,2.1,3.15,6.0,1.05,1.15,2.1,2.1][i]
        cam.position = Vector3(5,5,8)
        cam.look_at(Vector3.ZERO)
        var picture := TextureRect.new()
        tile.add_child(picture)
        picture.texture = viewport.get_texture()
        picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
        picture.offset_bottom = -22
        picture.offset_top = 4
        picture.mouse_filter = MOUSE_FILTER_IGNORE
        var text := UI.label(tile,Factory.NAMES[i] if i<8 else NAMES[i-8],14)
        text.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
        text.offset_top = -26
        text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        text.mouse_filter = MOUSE_FILTER_IGNORE
        tile.gui_input.connect(tile_input.bind(i,tile))
        tiles.append(tile)
        icons.append(picture.texture)

func section(title: String) -> GridContainer:
    var group := GridContainer.new()
    group.columns = 2
    var b := UI.button(self,"▾   "+title,fold_group.bind(group,title))
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    add_child(group)
    return group

func fold_group(group,title):
    group.visible = not group.visible
    get_child(group.get_index()-1).text = ("▾" if group.visible else "▸")+"   "+title

func tile_input(event: InputEvent,i: int,tile: Button):
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
        chosen.emit(i,tile.get_global_transform()*event.position)

func toggle():
    grid.visible = not grid.visible
    get_child(grid.get_index()-1).text = ("▾" if grid.visible else "▸")+"   基础几何体"



