extends RefCounted

# Workshop X right, Y forward, Z up. Stored transforms remain Godot-native.
const FRAME = Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const COMPONENT = [0,2,1]
const SIGN = [1,-1,1]

static func dimensions(native: Vector3) -> Vector3:
    return Vector3(native.x,native.z,native.y)
