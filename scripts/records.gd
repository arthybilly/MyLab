extends RefCounted

const Lib = preload("res://scripts/presets.gd")
const Store = preload("res://workshop/project_store.gd")
const ROOT = "user://scores/"
const AIM = ["sens","source","horizontal","vertical","invert","dpi","fov","axis","preset"]

static func folder(id) -> String:
    return ROOT+("map_"+str(id).sha256_text() if id is String else "builtin_"+str(id))+"/"

static func group(id, config: Dictionary) -> String:
    var d := config.duplicate(true)
    if id is String:
        if not d.has("training"):
            return ""
        d = {"objects":d.objects,"training":d.training,"template":d.template,"large":d.get("large_room",false)}
        d.training.erase("countdown")
        d.training.erase("duration")
        for o in d.objects:
            for k in ["title","paint","locked","base","id"]:
                o.erase(k)
            for k in ["tint","pulse","flash","sound","bar"]:
                o.get("rules",{}).erase(k)
    elif id>=5:
        for k in d.keys():
            if k!="size" and k!="depth" and k not in Lib.SPECIAL[id] and not (k=="hold" and id not in Lib.CLICK):
                d.erase(k)
        if id==6:
            if d.get("random_angle",false):
                d.erase("angle")
            else:
                for k in ["angle_min","angle_max","random_angle"]:
                    d.erase(k)
            if not d.get("random_side",false):
                d.erase("random_side")
        if id==7 and not d.get("random_pos",false):
            for k in ["random_pos","width","height"]:
                d.erase(k)
    else:
        var keys := ["size","depth","flat","capsule"]
        if d.capsule:
            keys.append("body_height")
        if id!=1:
            keys.append("width")
        if id in [1,2,3]:
            keys.append("height")
        if id==3:
            keys += ["grid","space"]
        else:
            keys += ["speed","hold","movement" if id==2 else "reverse"]
            if id==2 or d.reverse:
                keys.append("interval")
        if id==4:
            keys += ["gravity","gap_min","gap_max","random_jump"]
            keys += ["low","high"] if d.random_jump else ["jump"]
        for key in d.keys():
            if key not in keys:
                d.erase(key)
    # Preserve V0.9.x keys for 60-second records.
    if duration_of(id,config)==30:
        d.duration = 30
    return JSON.stringify(d).sha256_text()

static func duration_of(id,config: Dictionary) -> int:
    return int(config.get("training",{}).get("duration",60) if id is String else config.duration)

static func difficulty(id: int,config: Dictionary) -> String:
    var base := config.duplicate()
    base.duration = 60
    var key := group(id,base)
    for level in 4:
        if key==group(id,Lib.preset(id,level)):
            return Lib.LEVELS[level]
    return "自定义"

static func save(id, config: Dictionary, aim: Dictionary, stats: Dictionary) -> Dictionary:
    var r := stats.duplicate()
    r.id = id
    r.duration = duration_of(id,config)
    r.movie = false # Compatibility with older readers. No replay payload follows.
    r.title = config.title if id is String else Lib.TITLES[id]
    r.group = group(id,config)
    r.date = Time.get_datetime_string_from_system(false,true)
    r.stamp = int(Time.get_unix_time_from_system()*1000000)
    r.aim = {}
    for k in AIM:
        r.aim[k] = aim[k]
    if aim.has("delta_fov"):
        r.aim.delta_fov = aim.delta_fov
        r.aim.mdc = aim.mdc
    r.summary = ("%d 个目标 · %s"%[Store.Rules.count(config,"target"),Store.Rules.MODES[int(config.training.mode)]]) if id is String else ("直径 %.2f m · 距离 %.1f m"%[config.size,config.depth]+(" · %.1f m/s"%config.speed if id not in [3,5,6,7,9,14] else ""))
    if id is int:
        r.summary = difficulty(id,config)+" · "+r.summary
    var dir := folder(id)
    r.file = ""
    if DirAccess.make_dir_recursive_absolute(dir)!=OK:
        return r
    var path := dir+str(r.stamp)+".run"
    if FileAccess.file_exists(path):
        return r
    var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
    if f:
        f.store_var(r)
        f.store_var(config)
        f.flush()
        var ok := f.get_error()==OK
        f.close()
        if ok and DirAccess.rename_absolute(path+".tmp",path)==OK:
            r.file = path
    return r

static func list_runs(id) -> Array:
    var rows := []
    var dir := folder(id)
    if DirAccess.dir_exists_absolute(dir):
        for name in DirAccess.get_files_at(dir):
            if not name.ends_with(".run"):
                continue
            var f := FileAccess.open(dir+name,FileAccess.READ)
            if not f:
                continue
            var r = f.get_var(false)
            if r is Dictionary and r.get("id")==id and r.has_all(["stamp","date","group","score","time","rate","summary","aim","hits","shots","click","track","interval","combo","average","breaks","longest","destroyed","contact","title"]):
                r.file = dir+name
                rows.append(r)
    rows.sort_custom(func(a,b): return a.stamp<b.stamp)
    return rows

static func snapshot(r: Dictionary) -> Dictionary:
    var f := FileAccess.open(r.file,FileAccess.READ)
    if f:
        f.get_var(false)
        var d = f.get_var(false)
        if d is Dictionary:
            if r.id is String:
                if Store.validate(d) and not Store.Rules.issue(d):
                    Store.resize_room(d)
                    return d
            else:
                Lib.upgrade(r.id,d)
            if r.id is int and d.has_all(Lib.defaults(r.id).keys()) and Lib.validate(r.id,d)=="":
                return d
    return {}

static func export_csv(rows: Array) -> String:
    var path := ROOT+"MyLab_"+Time.get_datetime_string_from_system().replace(":","-")+"_"+str(Time.get_ticks_msec())+".csv"
    var f := FileAccess.open(path,FileAccess.WRITE)
    if not f:
        return ""
    f.store_string("\ufeff")
    f.store_csv_line(["项目","日期","配置","参数","秒","得分","命中率%","跟枪率%","命中","射击","最高连击","平均击中间隔","命中时长","最长跟枪","平均跟枪","脱靶","击毁","灵敏度","FOV","平均反应毫秒","完成切换","抢跑次数","最快反应毫秒","最慢反应毫秒","设定时长秒"])
    for r in rows:
        var title: String = r.title
        if title.strip_edges().left(1) in ["=","+","-","@"] or title.begins_with("\t"):
            title = "'"+title
        f.store_csv_line(PackedStringArray([title,r.date,r.group,r.summary,r.time,r.score,r.rate if r.click else "",100*r.contact/maxf(0.001,r.time) if r.track else "",r.hits,r.shots,r.combo,r.interval,r.contact,r.longest,r.average,r.breaks,r.destroyed,r.aim.sens,r.aim.fov,r.get("reaction",""),r.get("switches",""),r.get("early",""),r.get("fastest",""),r.get("slowest",""),r.get("duration",60)].map(func(v): return str(v))))
    f.flush()
    return ProjectSettings.globalize_path(path) if f.get_error()==OK else ""
