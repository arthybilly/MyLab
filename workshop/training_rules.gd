extends RefCounted

const MODES = ["单击射击","自动连射","自动跟枪","按住跟枪"]
const ENDINGS = ["永不消失","生命耗尽","命中次数","累计追踪","连续追踪"]
const MAP = {"mode":0,"rpm":600,"miss_cost":25,"duration":60,"countdown":0}
const TARGET = {"scored":true,"per_hit":100,"per_second":100,"bonus":0,"mode":-1,"rpm":0,"health":100,"damage":100,"dps":50,"end":1,"hits":3,
    "seconds":2.0,"life":0.0,"respawn":true,"delay":0.5,"limit":0,"flash":true,
    "tint":"39ef98","pulse":0.1,"bar":false,"sound":true}
const SPAWN = {"eye":1.7}
const LIMITS = {"miss_cost":[0,10000],"per_hit":[0,10000],"per_second":[0,10000],"bonus":[0,10000],"mode":[-1,3],"rpm":[0,2400],"duration":[0,3600],"countdown":[0,10],
    "health":[1,100000],"damage":[1,100000],"dps":[1,100000],"end":[0,4],"hits":[1,10000],
    "seconds":[0.05,3600],"life":[0,3600],"delay":[0,600],"limit":[0,10000],"pulse":[0,5],"eye":[0.1,10]}

static func valid(values, defaults: Dictionary) -> bool:
    if not values is Dictionary:
        return false
    for key in defaults:
        var v = values.get(key)
        if defaults[key] is bool:
            if not v is bool:
                return false
        elif key=="tint":
            if not v is String or not v.is_valid_html_color():
                return false
        else:
            if not (v is float or v is int) or not is_finite(v) or v<LIMITS[key][0] or v>LIMITS[key][1]:
                return false
            if defaults[key] is int and floor(v)!=v:
                return false
    return not defaults.has("duration") or (values.mode>=0 and values.rpm>0)

static func count(data: Dictionary,role: String) -> int:
    var total := 0
    for row in data.get("objects",[]):
        if row.get("role","")==role:
            total += 1
    return total

static func issue(data: Dictionary) -> String:
    if not data:
        return "项目文件无法读取"
    if count(data,"spawn")!=1:
        return "请先在「特殊对象」中放置一个玩家出生点"
    if count(data,"target")==0:
        return "请先在「训练目标」中放置球形或胶囊目标"
    for row in data.objects:
        if row.get("role")=="target" and row.has("motion") and row.motion.type!=0:
            var obj := preload("res://workshop/scene_object.gd").new()
            obj.kind = int(row.kind)
            obj.dimensions = obj.vec(row.size)
            obj.angles = obj.vec(row.angles)
            var error := obj.Motion.issue(row.motion,obj)
            obj.free()
            if error:
                return row.title+" · "+error
    return ""

static func mode(map: Dictionary, rules: Dictionary) -> int:
    return int(map.mode if rules.mode<0 else rules.mode)

static func rpm(map: Dictionary, rules: Dictionary) -> int:
    return int(map.rpm if rules.rpm==0 else rules.rpm)
