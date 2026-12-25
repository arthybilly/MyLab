extends MeshInstance3D

var role := "geometry"
const Motion = preload("res://workshop/motion_data.gd")
var motion := {}
var rules := {}
var pointer: Node3D
const DEFAULTS = [Vector3.ONE,Vector3.ONE,Vector3(1,2,1),Vector3(1,2,1),Vector3(0.6,1.8,0.6),
    Vector3(2,1,2),Vector3(5,0,5),Vector3(1,0.2,1)]
const MIN_SIZE = 0.001
const MAX_SIZE = 100000.0
var uid: int
var kind: int
var title: String
var triangles: TriangleMesh
var dimensions: Vector3
var original_size: Vector3
var angles := Vector3.ZERO
var locked := false
var paint := ""
var base_material: Material
var base_mesh: Mesh
var base_triangles: TriangleMesh

static func vec(a: Array) -> Vector3:
    return Vector3(a[0],a[1],a[2])

static func values(v: Vector3) -> Array:
    return [v.x,v.y,v.z]

static func valid_size(k: int,d: Vector3) -> bool:
    if not d.is_finite() or d[d.max_axis_index()]>MAX_SIZE or minf(d.x,d.z)<MIN_SIZE:
        return false
    if k==6:
        return d.y==0
    if d.y<MIN_SIZE or (k in [2,3,4,7] and d.x!=d.z):
        return false
    return (k!=4 or d.y>=d.x) and (k!=7 or d.x-2*d.y>=MIN_SIZE)

func initialize(data: Dictionary):
    role = data.get("role","geometry")
    if role!="geometry":
        var mat := StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = Color("008cff" if role=="target" else "ffbd5599")
        if role=="spawn":
            mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            pointer = Node3D.new()
            add_child(pointer)
            for i in 3:
                var part := MeshInstance3D.new()
                var shape := CylinderMesh.new()
                shape.bottom_radius = [0.035,0.14,0.15][i]
                shape.top_radius = [0.035,0.0,0.15][i]
                shape.height = [0.80,0.30,0.28][i]
                part.mesh = shape
                part.rotation.x = -PI/2
                part.position.z = [-0.45,-1.0,0.0][i]
                var ink := StandardMaterial3D.new()
                ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                ink.albedo_color = Color("ffcb57")
                part.material_override = ink
                pointer.add_child(part)
        material_override = mat
    base_mesh = mesh
    base_material = material_override
    base_triangles = triangles
    original_size = vec(data.get("base",data.size)) if kind==8 else DEFAULTS[kind]
    apply_record(data)

func record() -> Dictionary:
    var row := {"role":role,"rules":rules.duplicate(),"id":uid,"kind":kind,"title":title,"pos":values(position),"size":values(dimensions),
        "base":values(original_size),"angles":values(angles),"locked":locked,"paint":paint}

    if role=="target":
        row.motion = motion.duplicate()
    return row

func apply_record(data: Dictionary):
    if role=="target":
        motion = data.get("motion",Motion.BASE).duplicate()
    rules = data.get("rules",{}).duplicate()
    var d := vec(data.size) if data.has("size") and data.size.size()==3 else original_size
    var changed := dimensions!=d
    dimensions = d
    angles = vec(data.get("angles",[0,0,0]))
    locked = data.get("locked",kind==1)
    var color: String = data.get("paint","")
    if paint!=color:
        paint = color
        if paint=="":
            material_override = base_material
        else:
            var mat := StandardMaterial3D.new()
            mat.albedo_color = Color.from_string(paint,Color.WHITE)
            mat.cull_mode = BaseMaterial3D.CULL_DISABLED
            mat.roughness = 0.9
            if role=="target":
                mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            material_override = mat
    if changed:
        mesh = base_mesh
        triangles = base_triangles
        if d!=original_size and kind in [4,7]:
            if kind==4:
                var capsule := CapsuleMesh.new()
                capsule.radius = d.x/2
                capsule.height = d.y
                mesh = capsule
            else:
                var ring := TorusMesh.new()
                ring.outer_radius = d.x/2
                ring.inner_radius = d.x/2-d.y
                mesh = ring
            triangles = mesh.generate_triangle_mesh()
    var factors := Vector3.ONE
    if kind not in [4,7]:
        factors = Vector3(d.x/original_size.x,d.y/original_size.y if kind!=6 else 1.0,d.z/original_size.z)
    var rot := Basis.from_euler(angles*PI/180.0)
    if role=="spawn":
        angles.z = 0
        angles.x = clampf(angles.x,-89,89)
        rot = Basis(Vector3.UP,deg_to_rad(angles.y))
        pointer.transform = Transform3D(Basis.from_scale(Vector3.ONE/factors)*Basis(Vector3.RIGHT,deg_to_rad(angles.x)),Vector3.UP*(rules.eye-d.y/2)/factors.y)
    transform = Transform3D(rot*Basis.from_scale(factors),vec(data.pos))

func orientation() -> Basis:
    return Basis.from_euler(angles*PI/180.0)

func resized(start: Vector3, axis: int, value: float, uniform:=false) -> Vector3:
    if start[axis]<=0 or value<=0:
        return start
    var d := start
    if locked or uniform:
        d = start*(value/start[axis])
    else:
        d[axis] = value
        if kind in [2,3,4,7] and axis!=1:
            d.x = value
            d.z = value
        if kind==4 and d.x>d.y:
            d.y = d.x
    return d if valid_size(kind,d) else start
