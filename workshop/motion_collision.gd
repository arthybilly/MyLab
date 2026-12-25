extends RefCounted

var space := PhysicsServer3D.space_create()
var bodies := []
var shapes := []

func _notification(what):
    if what==NOTIFICATION_PREDELETE:
        for body in bodies:
            PhysicsServer3D.free_rid(body)
        PhysicsServer3D.free_rid(space)

func build(objects: Node3D):
    for obj in objects.get_children():
        if obj.role!="geometry":
            continue
        var shape: Shape3D
        if obj.kind in [0,8]:
            shape = BoxShape3D.new()
            shape.size = obj.dimensions
        else:
            shape = ConcavePolygonShape3D.new()
            var vertices: PackedVector3Array = obj.mesh.get_faces()
            var factors: Vector3 = obj.transform.basis.get_scale()
            for i in vertices.size():
                vertices[i] *= factors
            shape.set_faces(vertices)
            shape.backface_collision = true
        shapes.append(shape)
        var body := PhysicsServer3D.body_create()
        bodies.append(body)
        PhysicsServer3D.body_set_mode(body,PhysicsServer3D.BODY_MODE_STATIC)
        PhysicsServer3D.body_add_shape(body,shape.get_rid())
        PhysicsServer3D.body_set_state(body,PhysicsServer3D.BODY_STATE_TRANSFORM,Transform3D(obj.orientation(),obj.position))
        PhysicsServer3D.body_set_space(body,space)

func query(obj) -> PhysicsShapeQueryParameters3D:
    var q := PhysicsShapeQueryParameters3D.new()
    var d: Vector3 = obj.dimensions
    var shape: Shape3D
    if obj.kind==4:
        shape = CapsuleShape3D.new()
        shape.radius = d.x/2
        shape.height = d.y
    elif is_equal_approx(d.x,d.y) and is_equal_approx(d.y,d.z):
        shape = SphereShape3D.new()
        shape.radius = d.x/2
    else:
        shape = ConvexPolygonShape3D.new()
        var points: PackedVector3Array = obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        for i in points.size():
            points[i] *= d
        shape.points = points
    q.shape = shape
    q.transform = Transform3D(obj.orientation(),obj.position)
    return q

func sweep(q: PhysicsShapeQueryParameters3D,origin: Vector3,delta: Vector3) -> Dictionary:
    if bodies.is_empty() or delta.length_squared()<1e-14:
        return {}
    var state := PhysicsServer3D.space_get_direct_state(space)
    # Shape casts ignore initial overlaps. Start slightly behind a touching surface.
    var back := delta.normalized()*0.002
    q.transform.origin = origin-back
    var scan := delta+back*1.5
    q.motion = scan
    var fractions := state.cast_motion(q)
    if fractions.size()!=2 or fractions[0]>=1:
        return {}
    q.transform.origin = origin-back+scan*fractions[1]+delta.normalized()*0.0001
    q.motion = Vector3.ZERO
    var result := state.get_rest_info(q)
    var normal: Vector3 = result.get("normal",-delta.normalized())
    if normal.dot(delta)>=0:
        normal = -delta.normalized()
    return {"normal":normal,"fraction":clampf((fractions[0]*scan.length()-0.00215)/delta.length(),0,1)}
