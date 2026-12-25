extends RefCounted

const C = preload("res://workshop/coordinates.gd")
const TYPES = ["静止","直线","随机","抛物线"]
const BASE = {
    "type":0,"length":10.0,"yaw":0.0,"pitch":0.0,"roll":0.0,"initial":50.0,"reverse":false,
    "loop":0,"dwell":0.0,"width":10.0,"depth":4.0,"height":4.0,"x":true,"y":false,"z":true,
    "style":0,"jump":1.2,"gravity":9.81,"continuous":true,"jitter":false,
    "speed":3.0,"variable":false,"low":2.0,"high":6.0,"interval":1.0,
    "ease":false,"accel":15.0,"brake":25.0,"turn":0,"short":0.4,"long":1.5,
    "min_angle":45.0,"max_angle":180.0,"chance":0.0,"pause_min":0.1,"pause_max":0.4,
    "cx":0.0,"cy":0.0,"cz":0.0
}
const BOUNDS = {
    "type":[0,3],"loop":[0,2],"turn":[0,2],"style":[0,3],"initial":[0,100],"chance":[0,100],
    "yaw":[-360,360],"pitch":[-90,90],"roll":[-360,360],"min_angle":[0,180],"max_angle":[0,180],
    "cx":[-10000,10000],"cy":[-10000,10000],"cz":[-10000,10000],
    "speed":[0.01,150],"low":[0.01,150],"high":[0.01,150],"interval":[0.05,120],
    "gravity":[0.1,100],"jump":[0.01,100],"dwell":[0,60],"pause_min":[0,60],"pause_max":[0,60]
}
const LENGTHS = ["width","depth","height"]
const OFFSETS = ["cx","cy","cz"]

static func valid(m) -> bool:
    if not m is Dictionary:
        return false
    for k in BASE:
        var v = m.get(k)
        if BASE[k] is bool:
            if not v is bool:
                return false
        else:
            var bounds = BOUNDS.get(k,[0.01,1000])
            if not (v is float or v is int) or not is_finite(v) or v<bounds[0] or v>bounds[1]:
                return false
            if BASE[k] is int and floor(v)!=v:
                return false
    return m.low<=m.high and m.short<=m.long and m.pause_min<=m.pause_max and m.min_angle<=m.max_angle and (m.x or m.y or m.z)

static func frame(m: Dictionary) -> Basis:
    var yaw := Basis(Vector3.UP,deg_to_rad(m.yaw))
    var pitch := Basis(Vector3.BACK,deg_to_rad(0 if m.type==3 else m.pitch))
    return yaw*pitch*Basis(Vector3.RIGHT,deg_to_rad(m.roll if m.type==2 else 0))*C.FRAME

static func center(m: Dictionary,anchor: Vector3) -> Vector3:
    return anchor+C.FRAME*Vector3(m.cx,m.cy,m.cz)

static func set_center(m: Dictionary,anchor: Vector3,p: Vector3):
    var offset := C.FRAME.transposed()*(p-anchor)
    for i in 3:
        m[OFFSETS[i]] = offset[i]

static func line(m: Dictionary,anchor: Vector3,a: Vector3,b: Vector3):
    var v := C.FRAME.transposed()*(b-a)
    m.length = clampf(v.length(),0.01,1000)
    m.yaw = rad_to_deg(atan2(v.y,v.x))
    m.pitch = rad_to_deg(atan2(v.z,Vector2(v.x,v.y).length()))
    set_center(m,anchor,(a+b)/2)

# Support distance along an arbitrary world normal, including tilted capsules.
static func support(obj,n: Vector3) -> float:
    var local: Vector3 = obj.orientation().transposed()*n
    var half: Vector3 = obj.dimensions/2
    if obj.kind==4:
        return half.x+maxf(0,half.y-half.x)*absf(local.y)
    return (local*half).length()

static func limits(m: Dictionary,obj) -> Vector3:
    var b := frame(m)
    var d := Vector3(m.width,m.depth,m.height)/2
    for i in 3:
        d[i] -= support(obj,b[i])
    if m.type!=2:
        return Vector3(m.length/2-support(obj,b.x),0,0)
    return d

static func mask(m: Dictionary) -> Vector3:
    return Vector3(int(m.x),int(m.y),int(m.z))

static func issue(m: Dictionary,obj) -> String:
    if not valid(m):
        return "请检查数值上下限，至少开启一个运动轴"
    if m.type==0:
        return ""
    var d := limits(m,obj)
    if m.type==2:
        for i in 3:
            if d[i]<-0.00001 or (mask(m)[i]>0 and d[i]<0.0001):
                return "目标超出范围，请增大 "+"XYZ"[i]+" 轴尺寸"
    elif d.x<0.0001:
        return "运动距离必须大于目标在该方向的尺寸"
    return ""

static func speed(m: Dictionary) -> float:
    return (m.low+m.high)*0.5 if m.variable else m.speed

static func jump_time(m: Dictionary) -> float:
    return 2*sqrt(2*m.jump/m.gravity)

static func presets() -> Dictionary:
    var path := "user://motion_presets.json"
    var result := {}
    if FileAccess.file_exists(path):
        var data = JSON.parse_string(FileAccess.get_file_as_string(path))
        if data is Dictionary:
            for k in data:
                if valid(data[k]):
                    result[k] = data[k]
    return result

static func save_presets(data: Dictionary) -> bool:
    var path := "user://motion_presets.json"
    var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
    if not f:
        return false
    f.store_string(JSON.stringify(data))
    f.close()
    if not JSON.parse_string(FileAccess.get_file_as_string(path+".tmp")) is Dictionary:
        return false
    return DirAccess.rename_absolute(path+".tmp",path)==OK
