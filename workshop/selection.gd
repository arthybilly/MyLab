extends RefCounted

const Item = preload("res://workshop/scene_object.gd")
var selected: Item
var hovered: Item
var strong := highlight(true)
var soft := highlight(false)
var boxes := [edge_tint(false,false),edge_tint(true,false)]
var planes := [edge_tint(false,true),edge_tint(true,true)]

func edge_tint(active: bool, plane: bool) -> Material:
    var mat := ShaderMaterial.new()
    mat.shader = preload("res://workshop/edge_tint.gdshader")
    mat.set_shader_parameter("tint",Color("18cfff29" if active else "89e8ff12"))
    mat.set_shader_parameter("thickness",2.4 if active else 1.3)
    mat.set_shader_parameter("is_plane",plane)
    return mat

func overlay(obj: Item, active: bool) -> Material:
    if obj.kind in [0,8]:
        return boxes[int(active)]
    if obj.kind==6:
        return planes[int(active)]
    return strong if active else soft

func highlight(active: bool) -> Material:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.albedo_color = Color("39caff29" if active else "87ddff12")
    var edge := ShaderMaterial.new()
    edge.shader = preload("res://workshop/outline.gdshader")
    edge.set_shader_parameter("tint",Color("19d6ff" if active else "91dde9"))
    edge.set_shader_parameter("thickness",3.0 if active else 1.5)
    mat.next_pass = edge
    return mat

func hover(obj: Item):
    if obj==selected:
        obj = null
    if obj==hovered:
        return
    if hovered:
        hovered.material_overlay = null
    hovered = obj
    if obj:
        obj.material_overlay = overlay(obj,false)

func choose(obj: Item):
    hover(null)
    if selected:
        selected.material_overlay = null
    selected = obj
    if obj:
        obj.material_overlay = overlay(obj,true)

func pick(objects: Node3D, origin: Vector3, direction: Vector3) -> Dictionary:
    var nearest := INF
    var hit := {}
    for obj in objects.get_children():
        if not obj.visible:
            continue
        var inv: Transform3D = obj.transform.affine_inverse()
        var start := inv*origin
        var ray := (inv.basis*direction).normalized()
        if obj.get_aabb().grow(0.0001).intersects_ray(start,ray)==null:
            continue
        var result: Dictionary = obj.triangles.intersect_ray(start,ray)
        if result.is_empty():
            continue
        var point: Vector3 = obj.transform*result.position
        var distance := origin.distance_squared_to(point)
        if distance<nearest:
            nearest = distance
            hit = result
            hit.position = point
            hit.normal = (inv.basis.transposed()*hit.normal).normalized()
            hit.object = obj
            if hit.normal.dot(direction)>0:
                hit.normal = -hit.normal
    return hit


