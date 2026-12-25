extends RefCounted

const Item = preload("res://workshop/scene_object.gd")
const Rules = preload("res://workshop/training_rules.gd")
const DIR = "user://workshop/"
const STEPS = preload("res://workshop/placement.gd").STEPS

static func integer(v, minimum: int, maximum: int) -> bool:
    return (v is float or v is int) and v>=minimum and v<=maximum and floor(v)==v

static func triple(v) -> bool:
    if not v is Array or v.size()!=3:
        return false
    for n in v:
        if not (n is float or n is int) or not is_finite(n) or abs(n)>10000000:
            return false
    return true

static func validate(data) -> bool:
    if not data is Dictionary or not integer(data.get("format"),1,3) or not integer(data.get("template"),0,2):
        return false
    if not data.get("title") is String or data.title.strip_edges().is_empty() or data.title.length()>48:
        return false
    if not data.get("objects") is Array or not integer(data.get("snap"),0,STEPS.size()-1) or not data.get("grid") is bool:
        return false
    for key in ["camera","rotation","pivot"]:
        if not triple(data.get(key)):
            return false
    var speed = data.get("speed")
    if not (speed is float or speed is int) or not (speed>=0.25 and speed<=100):
        return false
    if data.format>=2:
        if not integer(data.get("rotate_snap"),0,7) or not integer(data.get("size_snap"),0,7):
            return false
        for flag in ["local_axes","stretch","labels"]:
            if not data.get(flag) is bool:
                return false
    if data.format==3 and (not Rules.valid(data.get("training"),Rules.MAP) or data.objects.any(func(v): return not v is Dictionary) or Rules.count(data,"spawn")>1):
        return false
    var ids := {}
    var names := {}
    for o in data.objects:
        if not o is Dictionary or not integer(o.get("id"),1,2147483647) or not integer(o.get("kind"),0,8):
            return false
        if not triple(o.get("pos")) or not o.get("title") is String or o.title.strip_edges()=="" or o.title.length()>48:
            return false
        if ids.has(int(o.id)) or names.has(o.title):
            return false
        ids[int(o.id)] = true
        names[o.title] = true
        if data.format>=2:
            if not triple(o.get("angles")) or not triple(o.get("size")) or not Item.valid_size(int(o.kind),Item.vec(o.size)):
                return false
            if not triple(o.get("base")) or not Item.valid_size(int(o.kind),Item.vec(o.base)):
                return false
            if not o.get("locked") is bool or not o.get("paint") is String or (o.paint!="" and not o.paint.is_valid_html_color()):
                return false
        if o.has("motion") and not preload("res://workshop/motion_data.gd").valid(o.motion):
            return false
        var role = o.get("role","geometry")
        if role not in ["geometry","target","spawn"] or (role!="geometry" and data.format<3):
            return false
        if role=="target" and (int(o.kind) not in [1,4] or not Rules.valid(o.get("rules"),Rules.TARGET)):
            return false
        if role=="spawn" and (o.kind!=4 or not Rules.valid(o.get("rules"),Rules.SPAWN)):
            return false
        if not o.get("rules",{}) is Dictionary:
            return false
        if o.kind==8 and (not triple(o.get("size")) or o.size.min()<=0):
            return false
    return true

static func read_file(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var data = JSON.parse_string(FileAccess.get_file_as_string(path))
    if data is Dictionary and data.get("format")==3 and data.get("training") is Dictionary and data.get("objects") is Array:
        if not data.training.has("miss_cost"):
            data.training.miss_cost = Rules.MAP.miss_cost
        for row in data.objects:
            if row is Dictionary and row.get("role")=="target" and row.get("rules") is Dictionary:
                for key in ["scored","per_hit","per_second","bonus"]:
                    if not row.rules.has(key):
                        row.rules[key] = Rules.TARGET[key]
    if not validate(data):
        return {}
    if data.format==3:
        data.training.duration = int(data.training.duration) if int(data.training.duration) in [0,30,60] else 60
    return data

# Only the template shell uses kind 8 and the six reserved initial IDs.
static func resize_room(data: Dictionary) -> bool:
    if data.get("template")!=1 or data.get("room_height")==40:
        return false
    var shell := preload("res://workshop/templates.gd").initial(1)
    for o in data.objects:
        if o.kind!=8 or o.id>6 or o.get("role","geometry")!="geometry":
            continue
        var part: Dictionary = shell[int(o.id)-1]
        o.pos = part.pos.duplicate()
        o.size = part.size.duplicate()
        o.base = part.size.duplicate()
        o.angles = [0,0,0]
    data.large_room = true
    data.cube_room = true
    data.room_height = 40
    return true

static func migrate_room(path: String,data: Dictionary):
    if not resize_room(data):
        return
    # Keep an independent, byte-identical archive even after later editor saves.
    var archive := "user://room_backups_091/"
    if DirAccess.make_dir_recursive_absolute(archive)!=OK:
        push_warning("无法备份旧地图，已仅在内存中调整训练室")
        return
    var digest := FileAccess.get_sha256(path)
    var backup := archive+path.get_file()+"."+digest+".bak"
    if not FileAccess.file_exists(backup):
        DirAccess.copy_absolute(path,backup)
    if digest=="" or not FileAccess.file_exists(backup) or FileAccess.get_sha256(backup)!=digest:
        push_warning("旧地图备份校验失败，未覆盖原文件")
        return
    # Resize the original document so unrelated legacy fields stay untouched.
    var original = JSON.parse_string(FileAccess.get_file_as_string(backup))
    if not original is Dictionary or not resize_room(original):
        return
    var temp := path+".091.tmp"
    var f := FileAccess.open(temp,FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(original,"",false,true))
        f.close()
        var checked := read_file(temp)
        if checked and FileAccess.get_sha256(path)==digest and DirAccess.rename_absolute(temp,path)==OK:
            data.clear()
            data.merge(checked)
            return
    push_warning("未能保存调整后的训练室，已保留原始文件")

static func read(id: String) -> Dictionary:
    var path := DIR+id+".json"
    var data := read_file(path)
    if data.is_empty():
        data = read_file(path+".bak")
        if data:
            data.recovered = true
            resize_room(data)
    else:
        migrate_room(path,data)
    return data

static func projects() -> Array:
    var result := []
    var seen := {}
    if not DirAccess.dir_exists_absolute(DIR):
        return result
    for file in DirAccess.get_files_at(DIR):
        if not (file.ends_with(".json") or file.ends_with(".json.bak")):
            continue
        var id := file.trim_suffix(".bak").trim_suffix(".json")
        if id in seen:
            continue
        seen[id] = true
        var data := read(id)
        result.append({"targets":Rules.count(data,"target"),"issue":Rules.issue(data),"id":id,"title":data.get("title","无法读取的项目"),"template":int(data.get("template",0)),
            "count":data.get("objects",[]).size(),"valid":not data.is_empty(),"backup":data.get("recovered",false),
            "time":FileAccess.get_modified_time(DIR+file)})
    result.sort_custom(func(a,b): return a.time>b.time)
    return result

static func write(id: String, data: Dictionary) -> String:
    if not validate(data):
        return "场景数据校验失败，未覆盖原项目"
    if DirAccess.make_dir_recursive_absolute(DIR)!=OK:
        return "无法创建工坊目录"
    var path := DIR+id+".json"
    var temp := path+".tmp"
    var file := FileAccess.open(temp,FileAccess.WRITE)
    if file==null:
        return "无法写入工坊目录"
    file.store_string(JSON.stringify(data,"",false,true))
    file.close()
    if read_file(temp).is_empty():
        return "写入校验失败，请检查磁盘空间"
    if read_file(path) and DirAccess.copy_absolute(path,path+".bak")!=OK:
        return "无法备份上次保存的内容"
    if DirAccess.rename_absolute(temp,path)!=OK:
        return "无法更新项目文件"
    return ""


# Only remove files belonging to a single listed project. Keep the main file until last.
static func delete_project(id: String,library) -> String:
    if id.is_empty() or not id.is_valid_filename() or id!=id.get_file():
        return "项目标识无效，无法删除。"
    var files := DirAccess.get_files_at(DIR)
    if not files.has(id+".json") and not files.has(id+".json.bak"):
        return "项目已不存在，请刷新列表。"
    var previous: String = library.custom
    var stars: Array = library.custom_stars.duplicate()
    var changed: bool = previous==id or stars.has(id)
    if changed:
        if previous==id:
            library.custom = ""
        library.custom_stars = stars.filter(func(key): return key!=id)
        if not library.save():
            library.custom = previous
            library.custom_stars = stars
            return "无法更新项目选择和收藏，已取消删除。"
    for ext in [".json.tmp",".png",".json.bak",".json"]:
        var filename: String = id+ext
        if files.has(filename) and DirAccess.remove_absolute(DIR+filename)!=OK:
            if changed:
                library.custom = previous
                library.custom_stars = stars
                if not library.save():
                    return "删除未完成，恢复收藏和选择失败。"
            return "删除未完成，请检查文件权限后重试。"
    return ""
