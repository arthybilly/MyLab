extends VBoxContainer

const UI = preload("res://workshop/widgets.gd")
const Data = preload("res://workshop/motion_data.gd")
var editor
var obj
var fields := {}
var sections := []
var tabs := []
var page := 0
var updating := false
var warning: Label
var presets: OptionButton
var actions := []
var axis_row: HBoxContainer
var endpoints: Button
var coords: VBoxContainer
var summary: Label

func setup(e,item):
    editor = e
    obj = item
    add_theme_constant_override("separation",6)
    field(self,"type","运动方式",Data.TYPES)
    warning = UI.label(self,"",14,Color("ffbf77"))
    warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var top := UI.box(self,true,3)
    for title in ["范围","节奏","预设"]:
        var b: Button = editor.tool_button(top,title,open.bind(tabs.size()))
        tabs.append(b)
        UI.grow(b)
        sections.append(UI.box(self,false,5))
    var area = sections[0]
    summary = UI.label(area,"",14,UI.MUTED)
    summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    axis_row = UI.box(area,true,3)
    UI.label(axis_row,"沿轴",14)
    for i in 3:
        UI.grow(editor.tool_button(axis_row,"XYZ"[i],axis.bind(i)))
    field(area,"length","全长  m")
    field(area,"initial","起始位置  %")
    field(area,"reverse","反向出发")
    field(area,"loop","到达端点",["往返","停止","循环"])
    field(area,"jump","跳跃高度  m")
    field(area,"gravity","重力  m/s²")
    field(area,"continuous","连续跳跃")
    field(area,"jitter","随机延迟")
    for i in 3:
        field(area,Data.LENGTHS[i],"XYZ"[i]+"  尺寸  m")
        field(area,"xyz"[i],"沿局部 "+"XYZ"[i]+" 运动")
    field(area,"yaw","方位角  °")
    field(area,"pitch","仰角  °")
    field(area,"roll","滚转角  °")
    for i in 3:
        field(area,Data.OFFSETS[i],"中心偏移 "+"XYZ"[i]+"  m")
    endpoints = editor.tool_button(area,"▸  端点坐标  m",toggle_coords)
    coords = UI.box(area)
    coords.hide()
    for end in ["A","B"]:
        for i in 3:
            field(coords,end+str(i),end+"  ·  "+"XYZ"[i])
    var tempo = sections[1]
    field(tempo,"variable","随机速度")
    field(tempo,"speed","速度  m/s")
    field(tempo,"low","最低速  m/s")
    field(tempo,"high","最高速  m/s")
    field(tempo,"interval","变速间隔  s")
    field(tempo,"ease","平滑变速")
    field(tempo,"accel","加速  m/s²")
    field(tempo,"brake","减速  m/s²")
    field(tempo,"style","变向方式",["平滑","瞬间","急停","混合"])
    field(tempo,"turn","变向触发",["仅边界","按时间","按距离"])
    field(tempo,"short","最短间隔")
    field(tempo,"long","最长间隔")
    field(tempo,"min_angle","最小转角  °")
    field(tempo,"max_angle","最大转角  °")
    field(tempo,"chance","变向停顿  %")
    field(tempo,"pause_min","最短停顿  s")
    field(tempo,"pause_max","最长停顿  s")
    field(tempo,"dwell","端点停留  s")
    var shelf = sections[2]
    UI.label(shelf,"本机共享  ·  使用相对位置",14,UI.MUTED)
    presets = OptionButton.new()
    presets.fit_to_longest_item = false
    presets.clip_text = true
    presets.focus_mode = FOCUS_NONE
    shelf.add_child(presets)
    for pair in [["应用预设","apply"],["保存为新预设","save"],["重命名","rename"],["删除","delete"]]:
        var button: Button = editor.tool_button(shelf,pair[0],preset.bind(pair[1]))
        if pair[1]!="save":
            actions.append(button)
    reload()
    sync()

func reload(selected:=""):
    presets.clear()
    for key in Data.presets():
        presets.add_item(key)
        if selected==key:
            presets.select(presets.item_count-1)
    for b in actions:
        b.disabled = presets.item_count==0

func preset(action: String):
    var title := presets.get_item_text(presets.selected) if presets.selected>=0 else ""
    if action=="apply":
        var values = Data.presets().get(title)
        if values:
            apply(values)
            open(0)
        return
    editor.prompt("preset_"+action,{"save":"保存运动预设","rename":"重命名运动预设","delete":"确定删除此预设？"}[action],obj.title if action=="save" else title)
    if action=="delete":
        editor.field.editable = false

func confirm(action: String,title: String):
    var data := Data.presets()
    var old := presets.get_item_text(presets.selected) if presets.selected>=0 else ""
    if action!="preset_delete" and data.has(title) and (action=="preset_save" or title!=old):
        editor.notice.text = "预设名称已存在"
        return
    if action=="preset_save":
        data[title] = obj.motion.duplicate()
    elif action=="preset_delete":
        data.erase(old)
    elif data.has(old):
        var value = data[old]
        data.erase(old)
        data[title] = value
    if not Data.save_presets(data):
        editor.notice.text = "写入预设失败"
        return
    reload(title)
    editor.close_prompt()

func toggle_coords():
    coords.visible = not coords.visible
    endpoints.text = ("▾" if coords.visible else "▸")+"  端点坐标  m"

func open(index: int):
    page = index
    for i in 3:
        sections[i].visible = i==index
        tabs[i].get_theme_stylebox("normal").bg_color = Color("147aad" if index==i else "233b53")

func field(parent,key: String,title: String,choices:=[]):
    var row := UI.box(parent,true,3)
    UI.grow(UI.label(row,title,14))
    var input
    if choices:
        input = OptionButton.new()
        for t in choices:
            input.add_item(t)
        input.item_selected.connect(update.bind(key))
    elif Data.BASE.get(key) is bool:
        input = CheckButton.new()
        input.toggled.connect(update.bind(key))
    else:
        input = SpinBox.new()
        var limits = Data.BOUNDS.get(key,[-10000000,10000000] if key.left(1) in ["A","B"] else [0.01,1000])
        input.min_value = limits[0]
        input.max_value = limits[1]
        input.step = 0.001
        input.get_line_edit().add_theme_font_size_override("font_size",14)
        input.value_changed.connect(update.bind(key))
    input.focus_mode = FOCUS_NONE
    input.custom_minimum_size.x = 108
    row.add_child(input)
    fields[key] = input

func axis(i: int):
    var m: Dictionary = obj.motion.duplicate()
    m.yaw = 90 if i==1 else 0
    m.pitch = 90 if i==2 else 0
    apply(m)

func apply(m: Dictionary):
    if not Data.valid(m):
        sync()
        editor.flash("请检查上下限，至少开启一个运动轴")
        return
    var row: Dictionary = obj.record()
    row.motion = m
    editor.transformer.edit(row)

func update(value,key: String):
    if updating or not is_inside_tree():
        return
    var m: Dictionary = obj.motion.duplicate()
    if key.left(1) in ["A","B"]:
        var mid := Data.center(m,obj.position)
        var half: Vector3 = Data.frame(m).x*m.length/2
        var points := [mid-half,mid+half]
        var i := 0 if key[0]=="A" else 1
        var v: Vector3 = Data.C.FRAME.transposed()*points[i]
        v[int(key[1])] = value
        points[i] = Data.C.FRAME*v
        Data.line(m,obj.position,points[0],points[1])
    else:
        m[key] = value
        if key=="type":
            if value==2 and m.turn==0:
                m.turn = 1
            if value==1:
                m.turn = 0
            page = 0
    apply(m)

func sync():
    updating = true
    var m: Dictionary = obj.motion
    warning.text = Data.issue(m,obj)
    warning.visible = warning.text!=""
    var mid := Data.center(m,obj.position)
    var half: Vector3 = Data.frame(m).x*m.length/2
    var on := ["type"]
    if m.type!=0:
        on += ["yaw","cx","cy","cz","variable","ease"]
        on += ["low","high","interval"] if m.variable else ["speed"]
        if m.ease:
            on += ["accel","brake"]
        if m.type!=3:
            on += ["pitch","turn"]
            if m.turn:
                on += ["short","long","chance","pause_min","pause_max"]
        if m.type==1:
            on += ["length","initial","reverse","loop","dwell"]
        if m.type==2:
            on += ["x","y","z","width","depth","height","roll"]
            if m.turn:
                on += ["style","min_angle","max_angle"]
        if m.type==3:
            on += ["length","jump","gravity","continuous","reverse"]
            if m.continuous:
                on += ["dwell","jitter"]
                if m.jitter:
                    on += ["pause_min","pause_max"]
    for k in fields:
        var input = fields[k]
        var endpoint: bool = k[0] in ["A","B"]
        input.get_parent().visible = endpoint or on.has(k)
        if endpoint:
            var p: Vector3 = mid-half if k[0]=="A" else mid+half
            input.set_value_no_signal((Data.C.FRAME.transposed()*p)[int(k[1])])
        elif input is OptionButton:
            input.select(int(m[k]))
        elif input is CheckButton:
            input.set_pressed_no_signal(m[k])
        else:
            input.set_value_no_signal(m[k])
    for k in ["short","long"]:
        fields[k].get_parent().get_child(0).text = ("最短" if k=="short" else "最长")+("距离  m" if m.turn==2 else "间隔  s")
    fields.chance.get_parent().visible = m.turn!=0 and (m.type==1 or (m.type==2 and m.style!=2))
    fields.speed.get_parent().get_child(0).text = "水平速度  m/s" if m.type==3 else "速度  m/s"
    fields.dwell.get_parent().get_child(0).text = "落地停留  s" if m.type==3 else "端点停留  s"
    summary.text = ["选择运动方式，或从预设中调用。","拖动 A / B 调整外边界，拖动中心平移。","拖动面或角调整范围，中心平移，转向点旋转。","拖动顶点调高度，落点调水平速度。虚线表示无障碍估算。"][int(m.type)]
    axis_row.visible = m.type==1
    endpoints.visible = m.type==1
    if m.type!=1 and coords.visible:
        toggle_coords()
    tabs[1].disabled = m.type==0
    open(0 if m.type==0 and page==1 else page)
    updating = false
