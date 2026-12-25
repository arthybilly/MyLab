extends RefCounted

const Item = preload("res://workshop/scene_object.gd")
var editor
var before := {}
var target: Item
var duplicate_preview := false

func begin(copy:=false):
    target = editor.selection.selected
    source_id = target.uid
    before = target.record()
    duplicate_preview = copy
    if copy:
        var row := before.duplicate(true)
        row.id = editor.next_id
        row.title = editor.next_title(target.kind)
        target = editor.insert(row,-1)
        editor.select(target)
        before = target.record()

func preview(row: Dictionary):
    target.apply_record(row)
    editor.last_pointer = Vector2.INF
    editor.inspector.sync()

func finish(cancel:=false):
    if not target:
        return
    var row := target.record()
    var changed := row!=before
    if duplicate_preview:
        var obj := target
        editor.select(null)
        editor.hierarchy.remove_entry(obj)
        editor.names.erase(obj.title)
        editor.by_id.erase(obj.uid)
        editor.objects.remove_child(obj)
        obj.queue_free()
        if changed and not cancel:
            editor.commit("insert",row,-1)
        else:
            editor.select(editor.by_id.get(source_id))
    elif cancel:
        preview(before)
    elif changed:
        editor.commit("edit",row,target.get_index(),before)
    target = null
    duplicate_preview = false
    before = {}

var source_id := -1

func edit(row: Dictionary):
    var obj = editor.selection.selected
    if obj and row!=obj.record():
        editor.commit("edit",row,obj.get_index(),obj.record())

func rotate(axis: int, degrees: float):
    var obj = editor.selection.selected
    var row = obj.record()
    var basis: Basis = obj.orientation()
    var direction := basis[axis] if editor.handles.local_axes else Basis.IDENTITY[axis]
    row.angles = Item.values((Basis(direction,deg_to_rad(degrees))*basis).get_euler()*180.0/PI)
    edit(row)

# Test vertices of both meshes, so a narrow support under a wide object also counts.
func vertex_gap(moving: Item, support: Item, down: bool, best: float) -> float:
    var inv := support.transform.affine_inverse()
    var ray := (inv.basis*(Vector3.DOWN if down else Vector3.UP)).normalized()
    var vertices: PackedVector3Array = moving.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    for vertex in vertices:
        var point: Vector3 = moving.transform*vertex
        var local := inv*point-ray*0.00001
        var hit := support.triangles.intersect_ray(local,ray)
        if hit:
            var dy: float = (point.y-(support.transform*hit.position).y)*(1 if down else -1)
            if dy>=-0.00005:
                best = minf(best,maxf(0,dy))
    return best

# Corner rays miss, for example, two long narrow beams crossing at right angles.
# For linear faces also compare heights where projected mesh edges cross.
func world_edges(obj: Item) -> Array:
    var points := obj.mesh.get_faces()
    var edges := []
    for i in range(0,points.size(),3):
        for j in 3:
            var a := obj.transform*points[i+j]
            var b := obj.transform*points[i+(j+1)%3]
            var line := Vector2(b.x-a.x,b.z-a.z)
            if line.length_squared()>0.00000001:
                edges.append([Vector2(a.x,a.z),line,a.y,b.y-a.y])
    return edges

func edge_gap(obj: Item, other: Item, best: float) -> float:
    var lower := world_edges(other)
    for top in world_edges(obj):
        for base in lower:
            var det: float = top[1].cross(base[1])
            if absf(det)<0.0000001:
                continue
            var start: Vector2 = base[0]-top[0]
            var t := start.cross(base[1])/det
            var u := start.cross(top[1])/det
            if t>=0 and t<=1 and u>=0 and u<=1:
                var dist: float = top[2]+t*top[3]-base[2]-u*base[3]
                if dist>=0:
                    best = minf(best,dist)
    return best

func drop():
    var obj: Item = editor.selection.selected
    if not obj:
        return
    var bounds := obj.transform*obj.get_aabb()
    var bottom := INF
    for v in obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        bottom = minf(bottom,(obj.transform*v).y)
    var gap := bottom if bottom>=0 else INF
    for other in editor.objects.get_children():
        if other==obj:
            continue
        var box: AABB = other.transform*other.get_aabb()
        if box.position.y>bounds.end.y or box.end.y<bottom-gap:
            continue
        if box.position.x>bounds.end.x or box.end.x<bounds.position.x or box.position.z>bounds.end.z or box.end.z<bounds.position.z:
            continue
        gap = vertex_gap(obj,other,true,gap)
        gap = vertex_gap(other,obj,false,gap)
        if obj.kind in [0,5,6,8] and other.kind in [0,5,6,8]:
            gap = edge_gap(obj,other,gap)
        if gap==0:
            break
    if is_finite(gap) and gap>0.00001:
        var row := obj.record()
        row.pos[1] -= gap
        edit(row)
    else:
        editor.flash("已贴地或下方没有支撑面")


