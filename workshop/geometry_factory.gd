extends RefCounted

const Item = preload("res://workshop/scene_object.gd")
const NAMES = ["长方体","球体","圆柱体","圆锥体","胶囊体","斜坡","平面","圆环体","长方体"]
const SIZES = ["1 × 1 × 1","Ø 1","Ø 1 × 2","Ø 1 × 2","Ø 0.6 × 1.8","2 × 1 × 2","5 × 5","Ø 1 / 0.6"]
var meshes := {}
var triangles := {}
var plain := StandardMaterial3D.new()
var room := ShaderMaterial.new()

func _init():
    plain.albedo_color = Color("c4cdd5")
    plain.roughness = 0.9
    plain.cull_mode = BaseMaterial3D.CULL_DISABLED
    room.shader = preload("res://materials/room.gdshader")

func configure_room(large: bool,cube:=false):
    if large:
        var size := preload("res://workshop/templates.gd").ROOM_SIZE if cube else Vector3(40,40,30)
        room.set_shader_parameter("half_span",size.x/2)
        room.set_shader_parameter("ceiling",size.z)

func ramp() -> ArrayMesh:
    var points := [Vector3(-1,-0.5,1),Vector3(1,-0.5,1),Vector3(-1,-0.5,-1),
        Vector3(1,-0.5,-1),Vector3(-1,0.5,-1),Vector3(1,0.5,-1)]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for face in [[0,2,4],[1,5,3],[0,1,3],[0,3,2],[2,3,5],[2,5,4],[0,4,5],[0,5,1]]:
        var a: Vector3 = points[face[0]]
        var b: Vector3 = points[face[1]]
        var c: Vector3 = points[face[2]]
        var normal := (c-a).cross(b-a).normalized()
        if normal.dot((a+b+c)/3.0-Vector3(0,-0.25,-0.3))<0:
            face.reverse()
            normal = -normal
        st.set_normal(normal)
        for j in face:
            st.add_vertex(points[j])
    return st.commit()

func geometry(kind: int) -> Mesh:
    if not meshes.has(kind):
        var shape: Mesh
        match kind:
            0: shape = BoxMesh.new()
            1: shape = SphereMesh.new()
            2,3:
                shape = CylinderMesh.new()
                if kind==3:
                    shape.top_radius = 0
            4:
                shape = CapsuleMesh.new()
                shape.radius = 0.3
                shape.height = 1.8
            5: shape = ramp()
            6:
                shape = PlaneMesh.new()
                shape.size = Vector2(5,5)
            7:
                shape = TorusMesh.new()
                shape.inner_radius = 0.3
                shape.outer_radius = 0.5
        meshes[kind] = shape
        triangles[kind] = shape.generate_triangle_mesh()
    return meshes[kind]

func create(data: Dictionary) -> Item:
    var obj := Item.new()
    obj.uid = int(data.id)
    obj.kind = int(data.kind)
    obj.title = data.title
    obj.name = "Object_"+str(obj.uid)
    obj.position = Vector3(data.pos[0],data.pos[1],data.pos[2])
    if obj.kind==8:
        var box := BoxMesh.new()
        box.size = Item.vec(data.get('base',data.size))
        obj.mesh = box
        obj.triangles = box.generate_triangle_mesh()
        obj.material_override = room
    else:
        obj.mesh = geometry(obj.kind)
        obj.triangles = triangles[obj.kind]
        obj.material_override = plain
    return obj
