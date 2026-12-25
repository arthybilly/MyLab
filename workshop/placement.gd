extends MeshInstance3D

const STEPS = [0.0,0.01,0.05,0.1,0.25,0.5,1.0,2.0]
var step_index := 5
var kind := -1
var valid := false
var vertices := PackedVector3Array()
var preview := StandardMaterial3D.new()
var last_normal := Vector3.ZERO
var support := 0.0

func _init():
    preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    preview.cull_mode = BaseMaterial3D.CULL_DISABLED
    preview.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material_override = preview
    hide()

func start(index: int, shape: Mesh):
    kind = index
    mesh = shape
    vertices = shape.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    last_normal = Vector3.ZERO
    valid = false
    hide()

func cancel():
    kind = -1
    valid = false
    hide()

func update_at(origin: Vector3, direction: Vector3, hit: Dictionary):
    var point = hit.position if hit else Plane(Vector3.UP,0).intersects_ray(origin,direction)
    valid = point!=null and origin.distance_to(point)<500.0
    show()
    if not valid:
        position = origin+direction*5
        preview.albedo_color = Color("ff506cab")
        return
    preview.albedo_color = Color("47ccffa8")
    var n: Vector3 = hit.normal if hit else Vector3.UP
    if not n.is_equal_approx(last_normal):
        last_normal = n
        support = -INF
        for v in vertices:
            support = maxf(support,-v.dot(n))
    var step: float = STEPS[step_index]
    var snapped: Vector3 = point
    if step>0:
        var axis := n.abs().max_axis_index()
        snapped = snapped.snapped(Vector3.ONE*step)
        snapped[axis] += n.dot(point-snapped)/n[axis]
    position = snapped+n*(support+(0.002 if kind==6 else 0.0))
