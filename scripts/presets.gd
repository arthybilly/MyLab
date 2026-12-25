extends RefCounted

const PATH := "user://presets.cfg"
const TITLES := ["水平跟枪","垂直跟枪","随机跟枪","6目标定位","横移跳跃","微调定位","大角度定位","反应速度","动态定位","目标切换","闪现跟枪","加速跟枪","遮挡跟枪","近距离跟枪","360° 定位"]
const CLICK = [3,5,6,7,8,14]
const TYPES = [5,5,5,4,5,4,4,7,4,6,5,5,5,5,4]
const SPECIAL = {
    5:{"size":0.15,"width":0.9,"height":0.6},
    6:{"random_angle":true,"random_side":true,"angle_min":45.0,"angle_max":120.0,"angle":80.0,"size":0.8},
    7:{"random_pos":true,"width":2.0,"height":1.0,"wait_min":0.5,"wait_max":2.5,"size":1.0},
    8:{"width":5.0,"height":2.5,"speed":4.0},
    9:{"width":5.0,"height":2.0,"dwell":0.35,"size":0.8},
    10:{"width":5.0,"height":2.0,"interval":1.5},
    11:{"width":6.0,"speed":7.0,"interval":2.0},
    12:{"width":6.0,"cover":2.0},
    13:{"depth":2.0,"width":2.5,"speed":5.0,"interval":0.45},
    14:{"size":1.0,"angle":45.0}
}
const FIELDS = {
    "random_angle":["随机角度"],"random_side":["随机方向"],"random_pos":["随机位置"],
    "angle_min":["最小角度 (°)",15,180,1.0],"angle_max":["最大角度 (°)",15,180,1.0],
    "depth":["目标距离 (m)",1,5,0.5],"size":["直径 (m)",0.05,2,0.05],"width":["水平范围 ± (m)",0.25,28,0.05],
    "height":["垂直范围 ± (m)",0.25,5.5,0.05],"angle":["切换角度 (°)",15,180,1.0],
    "speed":["速度 (m/s)",0.1,30,0.1],"wait_min":["最短等待 (秒)",0.1,5,0.05],
    "wait_max":["最长等待 (秒)",0.1,10,0.05],"dwell":["连续命中 (秒)",0.05,5,0.05],
    "interval":["周期 (秒)",0.1,10,0.05],"cover":["遮挡范围 (m)",0.1,20,0.1]
}
const BLUE := Color(0.03,0.69,1)
var custom := ""
var custom_stars := []
var current := 0
var favorites := []
var profiles := []

static func defaults(id: int) -> Dictionary:
    var d := {"size":0.5,"depth":10.0,"width":6.0 if id in [0,4] else 4.5,"height":3.0,
        "speed":3.0,"movement":0,"interval":1.2,"tint":BLUE,"active":Color(0.1,1,0.32),
        "feedback":true,"hold":false,"flat":false,"space":0.35,"grid":false,
        "capsule":false,"body_height":1.7,"random_jump":false,"jump":1.2,"low":0.6,"high":1.5,
        "gravity":9.81,"gap_min":1.5,"gap_max":4.0,"reverse":false,"duration":60,"countdown":0}
    if id>=5:
        d.merge(SPECIAL[id],true)
    return d

static func spacing(d: Dictionary) -> float:
    if d.flat:
        return d.size+d.space
    # Projected sphere silhouettes grow near the edges of the target plane.
    var scale := sqrt((d.depth*d.depth+d.width*d.width+d.height*d.height)/(d.depth*d.depth-d.size*d.size/4.0))
    return d.size*scale+d.space

static func validate(id: int, d: Dictionary) -> String:
    var r: float = d.size/2
    if d.capsule and (id==3 or d.flat or d.body_height<d.size or d.body_height>5):
        return "胶囊总高度不能小于直径，且不能超过 5 m"
    if id==4:
        if d.gap_min<0.1 or d.gap_min>10 or d.gap_max>20 or d.gap_min>d.gap_max:
            return "请检查跳跃间隔，最短间隔不能大于最长间隔"
        if d.gravity<1 or d.gravity>50 or d.jump<0.1 or d.jump>5 or (d.random_jump and (d.low<0.1 or d.high>5 or d.low>d.high)):
            return "请检查跳跃高度和重力，最低高度不能大于最高高度"
    var half: float = d.body_height/2 if d.capsule else r
    if id>=5:
        if d.depth<=r or d.depth+r>=(30 if id in [6,14] else 55) or d.width+r>=30 or d.height+r>=6:
            return "请缩小目标或调整距离与范围"
        if id==7 and d.wait_min>d.wait_max:
            return "最短等待不能大于最长等待"
        if id==12 and d.cover+d.size>=2*d.width:
            return "请减小掩体宽度或扩大横移范围"
        if id in [5,8,9,10] and minf(d.width,d.height)<d.size:
            return "水平和垂直范围均需至少为目标直径"
        if id==6 and d.random_angle and d.angle_min>d.angle_max:
            return "最小随机角度不能大于最大随机角度"
        if id in [6,14] and 2*d.depth*sin(deg_to_rad((d.angle_min if id==6 and d.random_angle else d.angle)/2))<=d.size:
            return "请增大切换角度或目标距离"
        return ""
    if d.width+r>=30 or (id in [1,2,3] and d.height+half>=6) or d.depth+r>=55 or d.depth<=r:
        return "请缩小目标或移动范围，避免目标穿过房间边界"
    if id==3:
        var pitch := spacing(d)
        if d.width<pitch or 2*d.height<pitch or (1+floori(2*d.width/pitch))*(1+floori(2*d.height/pitch))<7:
            return "请为六个目标和补位留出空间，扩大范围或减小直径及间距"
    return ""

const LEVELS = ["入门","简单","普通","困难"]

# Explicit profiles keep inactive settings and cosmetic preferences out of scoring.
static func preset(id: int,level: int) -> Dictionary:
    var d := defaults(id)
    d.size = snappedf(d.size*[2.0,1.5,1.0,0.7][level],0.05)
    d.speed = snappedf(d.speed*[0.5,0.666666667,1.0,1.666666667][level],0.1)
    match id:
        2:
            d.interval = [2.5,1.8,1.2,0.7][level]
        3:
            d.width = [3.0,3.5,4.5,6.0][level]
        4:
            d.jump = [0.5,0.8,1.2,1.8][level]
        5:
            d.size = [0.3,0.2,0.15,0.1][level]
        6:
            d.angle_min = [20.0,30.0,45.0,75.0][level]
            d.angle_max = [50.0,80.0,120.0,165.0][level]
        7:
            d.width = [0.5,1.0,2.0,3.5][level]
            d.height = [0.25,0.5,1.0,2.0][level]
        9:
            d.dwell = [0.15,0.25,0.35,0.5][level]
        10:
            d.interval = [3.0,2.0,1.5,0.8][level]
        11:
            d.interval = [4.0,3.0,2.0,1.2][level]
        12:
            d.cover = [0.5,1.0,2.0,3.0][level]
        13:
            d.interval = [1.2,0.8,0.45,0.25][level]
        14:
            d.angle = [15.0,30.0,45.0,75.0][level]
    return d

static func upgrade(id: int,d: Dictionary):
    if id==6 and not d.has("random_angle"):
        d.random_angle = false
        d.random_side = false
        d.angle_min = 45.0
        d.angle_max = 120.0
    if id==7 and not d.has("random_pos"):
        d.random_pos = false

func _init():
    var f := ConfigFile.new()
    f.load(PATH)
    var selected = f.get_value("menu","custom","")
    if selected is String and selected==selected.get_file():
        custom = selected
    var stars = f.get_value("menu","custom_stars",[])
    if stars is Array:
        custom_stars = stars
    current = clampi(f.get_value("menu","current",0),0,TITLES.size()-1)
    for id in TITLES.size():
        var d := defaults(id)
        if f.get_value(str(id),"star",false):
            favorites.append(id)
        for k in d:
            var value = f.get_value(str(id),k,d[k])
            if typeof(value)==typeof(d[k]):
                d[k] = value
        if id==6 and f.has_section("6") and not f.has_section_key("6","random_angle"):
            d.random_angle = false
            d.random_side = false
        if id==7 and f.has_section("7") and not f.has_section_key("7","random_pos"):
            d.random_pos = false
        if d.duration not in [0,30,60]:
            d.duration = 60
        profiles.append(d if validate(id,d)=="" else defaults(id))

func save() -> bool:
    var f := ConfigFile.new()
    f.set_value("menu","current",current)
    f.set_value("menu","custom",custom)
    f.set_value("menu","custom_stars",custom_stars)
    for id in TITLES.size():
        f.set_value(str(id),"star",favorites.has(id))
        for k in profiles[id]:
            f.set_value(str(id),k,profiles[id][k])
    return f.save(PATH)==OK
