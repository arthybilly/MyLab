extends CenterContainer

const Library = preload("res://scripts/presets.gd")
const CYAN = Color("61d5ff")
const DIM = Color("a6bed6")
signal delete_requested(entry: Dictionary)
signal edit_map(id: String)
const Store = preload("res://workshop/project_store.gd")
const Records = preload("res://scripts/records.gd")
const DESCRIPTIONS = ["左右匀速跟枪","上下匀速跟枪","二维随机运动","命中后立即补位","横移中随机跳跃","小范围快速微调","左右大角度甩枪","等待目标出现再点击","点击移动目标","连续跟住后切换","移动中定时瞬移","周期加速与减速","掩体后无法命中","近距离急停变向","转身寻找下一目标"]
var best_cache := {}
var map_entries := []
var query := ""
var grid_view: GridContainer
var category := 0
signal history(id, config)
signal launch
signal leave
var library := Library.new()
var edit_id := -1
var draft := {}
var level_buttons := []
var level_text: Label
var fields := {}
var frame := PanelContainer.new()
var content := VBoxContainer.new()
var notice := Label.new()
var previews := []
var clock := 0.0
var discard := ConfirmationDialog.new()

func skin(color: Color, margin:=0, radius:=10) -> StyleBoxFlat:
    var bg := StyleBoxFlat.new()
    bg.set_corner_radius_all(radius)
    bg.set_content_margin_all(margin)
    bg.bg_color = color
    return bg

func _ready():
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    add_child(frame)
    frame.custom_minimum_size = Vector2(990,630)
    frame.add_theme_stylebox_override("panel",skin(Color("0e1b2c"),24,18))
    frame.add_child(content)
    content.add_theme_constant_override("separation",14)
    add_child(discard)
    discard.title = "尚未保存"
    discard.dialog_text = "放弃本次项目配置？"
    discard.ok_button_text = "放弃修改"
    discard.cancel_button_text = "继续编辑"
    discard.confirmed.connect(browse)
    notice.modulate = Color("ffbc7b")
    notice.add_theme_font_size_override("font_size",15)
    content.add_child(notice)

func line(parent: Control) -> HBoxContainer:
    var row := HBoxContainer.new()
    parent.add_child(row)
    row.add_theme_constant_override("separation",10)
    return row

func expand(c: Control):
    c.size_flags_horizontal = SIZE_EXPAND_FILL
    return c

func label(parent: Control, text: String, size:=16, color:=Color.WHITE) -> Label:
    var l := Label.new()
    parent.add_child(l)
    l.text = text
    l.modulate = color
    l.add_theme_font_size_override("font_size",size)
    return l

func button(parent: Control, text: String, action: Callable, primary:=false) -> Button:
    var b := Button.new()
    parent.add_child(b)
    b.text = text
    b.add_theme_font_size_override("font_size",16)
    b.custom_minimum_size.y = 38
    b.add_theme_stylebox_override("normal",skin(Color("167ab0" if primary else "233c56"),9))
    b.add_theme_stylebox_override("hover",skin(Color("258fc7" if primary else "325b80"),9))
    b.add_theme_stylebox_override("pressed",skin(Color("126490"),9))
    b.pressed.connect(action)
    return b

func clear():
    previews.clear()
    fields.clear()
    notice.text = ""
    for child in content.get_children():
        if child!=notice:
            content.remove_child(child)
            child.queue_free()
    notice.hide()

func error(message: String):
    notice.text = message
    notice.show()

func browse():
    clear()
    best_cache.clear()
    map_entries = Store.projects() if category in [0,2,3] else []
    edit_id = -1
    var header := line(content)
    button(header,"‹  返回",back)
    expand(label(header,"  项目选择",25))
    var search := LineEdit.new()
    header.add_child(search)
    search.placeholder_text = "搜索训练项目"
    search.clear_button_enabled = true
    search.custom_minimum_size = Vector2(290,40)
    search.text = query
    search.text_changed.connect(func(s): query = s; populate())
    var body := line(content)
    body.size_flags_vertical = SIZE_EXPAND_FILL
    var side := VBoxContainer.new()
    body.add_child(side)
    side.custom_minimum_size.x = 138
    side.add_theme_constant_override("separation",7)
    for i in [0,3,1,4,5,6,7,2]:
        if i in [1,2]:
            side.add_child(HSeparator.new())
        var b := button(side,["全部项目","内置项目","自定义项目","★  收藏","     定位","     跟枪","     切换","     反应"][i],filter.bind(i),category==i)
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    var scroll := ScrollContainer.new()
    body.add_child(scroll)
    expand(scroll)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    grid_view = GridContainer.new()
    scroll.add_child(grid_view)
    expand(grid_view)
    grid_view.columns = 2
    grid_view.add_theme_constant_override("h_separation",12)
    grid_view.add_theme_constant_override("v_separation",14)
    populate()
    content.move_child(notice,-1)

func populate():
    var grid := grid_view
    previews.clear()
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    var term := query.strip_edges().replace(" ","").replace("°","")
    for id in Library.TITLES.size():
        if category==2 or (category>=4 and Library.TYPES[id]!=category):
            continue
        if category==3 and id not in library.favorites:
            continue
        if term.is_empty() or Library.TITLES[id].replace(" ","").replace("°","").findn(term)>=0:
            card(grid,id)
    if category in [0,2,3]:
        for entry in map_entries:
            if category==3 and entry.id not in library.custom_stars:
                continue
            if term.is_empty() or entry.title.replace(" ","").findn(term)>=0:
                custom_card(grid,entry)
    if grid.get_child_count()==0:
        label(grid,"没有匹配的项目" if term else ("点击 ☆ 收藏训练项目" if category==3 else "在创意工坊保存地图后，可在这里训练。"),17,DIM)

func filter(active: int):
    category = active
    browse()

func best(id,d: Dictionary) -> String:
    if best_cache.has(id):
        return best_cache[id]
    if id is String:
        d = Store.read(id)
    if not d:
        return "—"
    var key := Records.group(id,d)
    var top := -1
    for r in Records.list_runs(id):
        if r.group==key:
            top = maxi(top,r.score)
    best_cache[id] = str(top) if top>=0 else "—"
    return best_cache[id]

func favorite(id: int):
    if library.favorites.has(id):
        library.favorites.erase(id)
    else:
        library.favorites.append(id)
    browse()
    if not library.save():
        error("收藏保存失败")

func card(grid: GridContainer,id: int):
    var tile := PanelContainer.new()
    grid.add_child(tile)
    tile.custom_minimum_size = Vector2(365,241)
    tile.size_flags_horizontal = SIZE_EXPAND_FILL
    var bg := skin(Color("162a41"),15,14)
    bg.set_border_width_all(1)
    bg.border_color = Color("399ecd" if id==library.current and library.custom=="" else "29445d")
    tile.add_theme_stylebox_override("panel",bg)
    var stack := VBoxContainer.new()
    tile.add_child(stack)
    stack.add_theme_constant_override("separation",8)
    var top := line(stack)
    label(top,"%02d"%(id+1),15,CYAN)
    label(top,Library.TITLES[id],21)
    expand(label(top,"当前项目" if id==library.current and library.custom=="" else "",14,CYAN))
    var star := button(top,"★" if id in library.favorites else "☆",favorite.bind(id))
    star.tooltip_text = "移除收藏" if id in library.favorites else "添加收藏"
    star.add_theme_color_override("font_color",Color("ffcc69") if id in library.favorites else DIM)
    var canvas := Control.new()
    stack.add_child(canvas)
    canvas.custom_minimum_size.y = 104
    canvas.size_flags_vertical = SIZE_EXPAND_FILL
    canvas.draw.connect(paint.bind(canvas,id))
    previews.append([tile,canvas])
    var actions := line(stack)
    var d: Dictionary = library.profiles[id]
    var info := line(stack)
    stack.move_child(info,actions.get_index())
    expand(label(info,Records.difficulty(id,d)+" · "+DESCRIPTIONS[id],14,DIM)).clip_text = true
    label(info,"最佳  "+best(id,d),14,CYAN)
    expand(label(actions,"无限时间" if d.duration==0 else "%d 秒"%d.duration,14,DIM))
    button(actions,"成绩",history.emit.bind(id,d))
    button(actions,"  配置  ",edit.bind(id))
    button(actions,"  开始训练  ",start.bind(id),true)

func _process(dt: float):
    if not is_visible_in_tree():
        return
    clock += dt
    for pair in previews:
        if pair[0].get_global_rect().has_point(get_global_mouse_position()):
            pair[1].set_meta("time",clock)
            pair[1].queue_redraw()

func paint(c: Control, id: int):
    var t := float(c.get_meta("time",0.6))
    var mid := c.size*0.5
    var tint: Color = library.profiles[id].tint
    c.draw_style_box(skin(Color("0b1e32")),Rect2(Vector2.ZERO,c.size))
    for x in range(15,int(c.size.x),20):
        for y in range(12,int(c.size.y),20):
            c.draw_circle(Vector2(x,y),1,Color("29435d"))
    if id>=5:
        var u := sin(t*2)
        var step := floorf(t*1.6)
        var offset := Vector2(0,0)
        match id:
            5,9:
                offset = Vector2(sin(step*4),cos(step*5))*(20 if id==5 else 39)
                if id==9:
                    c.draw_arc(mid+offset,16,0,TAU*fposmod(t*1.6,1),36,CYAN,2,true)
            6:
                offset.x = 105 if int(step)%2 else -105
            7:
                if fposmod(t,2)>1.2:
                    c.draw_arc(mid,15,0,TAU,32,DIM,1,true)
                    return
            8,10:
                offset = Vector2(u*98,29*cos(t*3))
                if id==10:
                    offset.y = 27 if int(step)%2 else -27
            11:
                offset.x = 120*sin(t*2-0.8*sin(t*2))
            12:
                offset.x = u*120
            13:
                offset.x = sin(t*6)*112
            14:
                c.draw_arc(mid,37,0,TAU,60,DIM,1,true)
                offset = Vector2.from_angle(step*2.4)*37
        orb(c,mid+offset,tint,5 if id==5 else (16 if id==13 else 9))
        if id==12:
            c.draw_rect(Rect2(mid-Vector2(24,43),Vector2(48,86)),Color("425e79"))
        return
    if id==3:
        for i in 6:
            var p := mid+Vector2(72*(i%3-1),-21 if i<3 else 21)
            orb(c,p,Color("83f6b8") if int(t*3)%6==i else tint,8)
        return
    var points := PackedVector2Array()
    for i in 101:
        var u := i/50.0-1.0
        var p: Vector2 = [Vector2(132*u,0),Vector2(0,35*u),Vector2(128*u,26*sin(5*u)+7*sin(11*u)),Vector2.ZERO,Vector2(132*u,24-51*maxf(0,1-6.25*u*u))][id]
        points.append(mid+p)
    c.draw_polyline(points,Color("477495"),2,true)
    for i in [0,100]:
        c.draw_circle(points[i],4,CYAN,false,1.3,true)
    var f := 50+49*sin(t*1.7)
    var pos := points[int(f)].lerp(points[int(f)+1],f-floor(f))
    var profile: Dictionary = library.profiles[id]
    if profile.capsule:
        var r := clampf(15*profile.size/profile.body_height,2,15)
        var side := Vector2.UP*(15-r)
        c.draw_line(pos-side,pos+side,tint,2*r,true)
        c.draw_circle(pos-side,r,tint,true,-1,true)
        c.draw_circle(pos+side,r,tint,true,-1,true)
    elif profile.flat:
        c.draw_circle(pos,10,tint,true,-1,true)
    else:
        orb(c,pos,tint,10)

func orb(c: Control,p: Vector2,tint: Color,r: float):
    c.draw_circle(p,r+5,Color(CYAN,0.12),true,-1,true)
    c.draw_circle(p,r,tint,true,-1,true)
    c.draw_circle(p+Vector2(-2,-3),r*0.45,Color(1,1,1,0.3),true,-1,true)

func start(id: int):
    library.custom = ""
    library.current = id
    if not library.save():
        error("无法保存项目选择，请检查写入权限")
        return
    launch.emit()

func back():
    var focus := get_viewport().gui_get_focus_owner()
    if focus is LineEdit and focus.get_parent() is SpinBox:
        focus.get_parent().apply()
    if edit_id<0:
        leave.emit()
    elif draft!=library.profiles[edit_id]:
        discard.popup_centered()
    else:
        browse()

func row(parent: Control,k: String,text: String,control: Control):
    var h := line(parent)
    var title := label(h,text)
    title.custom_minimum_size.x = 158
    h.add_child(control)
    expand(control)
    control.custom_minimum_size.y = 34 if edit_id==4 else 40
    fields[k] = control

func number(parent: Control,k: String,text: String,lo: float,hi: float,step: float):
    var spin := SpinBox.new()
    row(parent,k,text,spin)
    spin.get_line_edit().add_theme_stylebox_override("normal",skin(Color("1e334b"),6))
    spin.min_value = lo
    spin.max_value = hi
    spin.step = step
    spin.value = draft[k]
    spin.get_line_edit().select_all_on_focus = true
    spin.value_changed.connect(func(v): draft[k] = int(v) if draft[k] is int else v)

func pick(parent: Control,k: String,text: String,choices: Array):
    var select := OptionButton.new()
    row(parent,k,text,select)
    select.add_theme_stylebox_override("normal",skin(Color("1e334b"),7))
    for item in choices:
        select.add_item(item)
    select.select(int(draft[k]))
    select.item_selected.connect(func(i): draft[k] = bool(i) if typeof(draft[k])==TYPE_BOOL else i)

func color(parent: Control,k: String,text: String):
    var picker := ColorPickerButton.new()
    row(parent,k,text,picker)
    picker.edit_alpha = false
    picker.color = draft[k]
    picker.color_changed.connect(func(v): draft[k] = v)

func column(h: Control,text: String) -> VBoxContainer:
    var col := VBoxContainer.new()
    h.add_child(col)
    expand(col)
    col.add_theme_constant_override("separation",4 if edit_id==4 else 10)
    label(col,text,18,CYAN)
    return col

func update_level(_value=null):
    var name_now := Records.difficulty(edit_id,draft)
    level_text.text = name_now if name_now=="自定义" else ""
    for b in level_buttons:
        b.button_pressed = b.text==name_now
    if edit_id==6:
        fields.angle.get_parent().visible = not draft.random_angle
        for k in ["angle_min","angle_max"]:
            fields[k].get_parent().visible = draft.random_angle
    if edit_id==7:
        for k in ["width","height"]:
            fields[k].get_parent().visible = draft.random_pos

func choose_level(level: int):
    var chosen := Library.preset(edit_id,level)
    for k in ["duration","countdown","tint","active","feedback"]:
        chosen[k] = draft[k]
    edit(edit_id,false,chosen)

func edit(id: int,reset:=false,chosen:={}):
    clear()
    edit_id = id
    draft = Library.defaults(id) if reset else library.profiles[id].duplicate()
    if chosen:
        draft = chosen
    var head := line(content)
    button(head,"‹  返回",back)
    expand(label(head,"  "+Library.TITLES[id]+"   /   项目配置",23))
    level_text = label(head,"",15,CYAN)
    label(head,"难度",15,DIM)
    level_buttons.clear()
    for i in 4:
        var btn := button(head,Library.LEVELS[i],choose_level.bind(i))
        btn.toggle_mode = true
        btn.add_theme_stylebox_override("pressed",skin(Color("1489be"),9))
        level_buttons.append(btn)
    content.add_child(HSeparator.new())
    var scroll := ScrollContainer.new()
    content.add_child(scroll)
    scroll.size_flags_vertical = SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var cols := line(scroll)
    expand(cols)
    cols.add_theme_constant_override("separation",32)
    cols.size_flags_vertical = SIZE_EXPAND_FILL
    var a := column(cols,"目标与时间")
    number(a,"size","直径 (m)",0.05,2,0.05)
    number(a,"depth","目标距离 (m)",1 if id==13 else 2,5 if id==13 else (28 if id in [6,14] else 50),0.5)
    if id>=5:
        label(a,DESCRIPTIONS[id],15,CYAN)
    elif id==3:
        pick(a,"flat","目标外观",["球体","圆形平面"])
    else:
        var shape := OptionButton.new()
        row(a,"shape","目标外观",shape)
        shape.add_theme_stylebox_override("normal",skin(Color("1e334b"),7))
        for choice in ["球体","圆形平面","胶囊体"]:
            shape.add_item(choice)
        shape.select(2 if draft.capsule else int(draft.flat))
        number(a,"body_height","胶囊总高度 (m)",0.05,5,0.05)
        fields.body_height.get_parent().visible = draft.capsule
        shape.item_selected.connect(func(i):
            draft.flat = i==1
            draft.capsule = i==2
            fields.body_height.get_parent().visible = draft.capsule)
    color(a,"tint","目标颜色")
    var duration := OptionButton.new()
    row(a,"duration","训练时间",duration)
    duration.add_item("30 秒 · 计分")
    duration.add_item("60 秒 · 计分")
    duration.add_item("无限时间 · 不计分")
    duration.select([30,60,0].find(draft.duration))
    duration.item_selected.connect(func(i): draft.duration = [30,60,0][i])
    number(a,"countdown","倒计时 (秒)",0,5,1)
    var b := column(cols,"目标分布" if id==3 else "运动与判定")
    if id>=5:
        for k in Library.SPECIAL[id]:
            if k in ["size","depth"]:
                continue
            if k=="random_angle":
                pick(b,k,"角度模式",["固定角度","随机角度"])
                continue
            if k=="random_side":
                pick(b,k,"切换方向",["左右交替","随机左右"])
                continue
            if k=="random_pos":
                pick(b,k,"出现位置",["固定中央","随机位置"])
                continue
            var spec: Array = Library.FIELDS[k]
            var caption: String = spec[0]
            if k=="interval":
                caption = {10:"瞬移间隔 (秒)",11:"变速周期 (秒)",13:"变向间隔 (秒)"}[id]
            if id==14 and k=="angle":
                caption = "最小转角 (°)"
            if id==11 and k=="speed":
                caption = "峰值速度 (m/s)"
            number(b,k,caption,spec[1],spec[2],spec[3])
        if id not in Library.CLICK:
            pick(b,"hold","追踪判定",["自动追踪","按住左键"])
            pick(b,"feedback","命中变色",["关闭","开启"])
            color(b,"active","命中颜色")
        else:
            label(b,"点击命中 +100 分，空枪 −25 分",15,DIM)
            if id==7:
                label(b,"抢跑 −100 分，重新随机等待",15,Color("ffbc7b"))
    elif id!=1:
        number(b,"width","水平范围 ± (m)",0.25,28,0.05)
    if id==4:
        pick(a,"random_jump","跳跃高度",["固定","随机"])
        number(a,"jump","固定高度 (m)",0.1,5,0.05)
        number(a,"low","最低高度 (m)",0.1,5,0.05)
        number(a,"high","最高高度 (m)",0.1,5,0.05)
        fields.random_jump.item_selected.connect(show_heights)
        show_heights(int(draft.random_jump))
        number(b,"gravity","重力 (m/s²)",1,50,0.01)
        number(b,"gap_min","最短跳跃间隔 (秒)",0.1,10,0.1)
        number(b,"gap_max","最长跳跃间隔 (秒)",0.1,20,0.1)
    if id in [1,2,3]:
        number(b,"height","垂直范围 ± (m)",0.25,5.5,0.05)
    if id==3:
        pick(b,"grid","生成方式",["随机分布","规则网格"])
        number(b,"space","最小边缘间距 (m)",0,4,0.05)
        label(b,"左键命中后立即补位，场上保持六个目标。",15,DIM)
    elif id<5:
        number(b,"speed","速度 (m/s)",0.1,30,0.1)
        if id==2:
            pick(b,"movement","运动方式",["平滑随机","急停变向","混合运动"])
            number(b,"interval","变向间隔 (秒)",0.1,5,0.1)
        else:
            pick(b,"reverse","变向方式",["边界折返","随机变向"])
            number(b,"interval","随机间隔 (秒)",0.1,5,0.1)
        pick(b,"hold","追踪判定",["自动追踪","按住左键"])
        pick(b,"feedback","命中变色",["关闭","开启"])
        color(b,"active","命中颜色")
    content.move_child(notice,-1)
    var footer := line(content)
    button(footer,"恢复默认值",edit.bind(id,true))
    expand(label(footer,"保存后下次开始训练时生效",15,DIM))
    button(footer,"  保存  ",save.bind(false))
    button(footer,"  保存并训练  ",save.bind(true),true)
    for field in fields.values():
        if field is SpinBox:
            field.value_changed.connect(update_level)
        elif field is OptionButton:
            field.item_selected.connect(update_level)
    update_level()

func show_heights(index: int):
    fields.jump.get_parent().visible = index==0
    fields.low.get_parent().visible = index==1
    fields.high.get_parent().visible = index==1

func save(run: bool):
    var focus := get_viewport().gui_get_focus_owner()
    if focus is LineEdit and focus.get_parent() is SpinBox:
        focus.get_parent().apply()
    var issue := Library.validate(edit_id,draft)
    if issue!="":
        error(issue)
        return
    var previous = library.profiles[edit_id]
    library.profiles[edit_id] = draft.duplicate()
    if not library.save():
        library.profiles[edit_id] = previous
        error("配置保存失败，请检查写入权限")
        return
    if run:
        start(edit_id)
    else:
        browse()




func custom_card(grid: GridContainer,entry: Dictionary):
    var id: String = entry.id
    var tile := PanelContainer.new()
    grid.add_child(tile)
    tile.custom_minimum_size = Vector2(365,241)
    tile.size_flags_horizontal = SIZE_EXPAND_FILL
    var bg := skin(Color("162a41"),15,14)
    bg.set_border_width_all(1)
    bg.border_color = Color("399ecd" if id==library.custom else "29445d")
    tile.add_theme_stylebox_override("panel",bg)
    var stack := VBoxContainer.new()
    tile.add_child(stack)
    stack.add_theme_constant_override("separation",8)
    var top := line(stack)
    label(top,"自定义",14,CYAN)
    var title := label(top,entry.title,19)
    expand(title)
    title.clip_text = true
    title.tooltip_text = entry.title
    if library.custom==id:
        label(top,"当前项目",13,CYAN)
    var star := button(top,"★" if id in library.custom_stars else "☆",star_map.bind(id))
    star.add_theme_color_override("font_color",Color("ffcc69") if id in library.custom_stars else DIM)
    var art := TextureRect.new()
    stack.add_child(art)
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    art.custom_minimum_size.y = 104
    art.size_flags_vertical = SIZE_EXPAND_FILL
    var path := Store.DIR+id+".png"
    if FileAccess.file_exists(path):
        var img := Image.load_from_file(path)
        if img and not img.is_empty():
            art.texture = ImageTexture.create_from_image(img)
    if not art.texture:
        var fallback := label(art,["空白场景","默认训练室","开放平台"][entry.template],18,DIM)
        fallback.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    var actions := line(stack)
    var info := line(stack)
    stack.move_child(info,actions.get_index())
    label(info,"最佳  "+best(id,{}),14,CYAN)
    var count := label(info,"%d 个目标"%entry.targets+(" · 待配置" if entry.issue else ""),15,DIM)
    count.clip_text = true
    count.tooltip_text = entry.issue
    expand(count)
    button(actions,"成绩",func(): history.emit(id,Store.read(id))).disabled = not entry.valid
    button(actions,"  编辑  ",edit_map.emit.bind(id)).disabled = not entry.valid
    var remove := preload("res://workshop/widgets.gd").danger(button(actions,"删除",delete_requested.emit.bind(entry)))
    remove.tooltip_text = "永久删除  ·  "+entry.title
    button(actions,"  开始训练  ",start_map.bind(id),true).tooltip_text = entry.issue

func star_map(id: String):
    if id in library.custom_stars:
        library.custom_stars.erase(id)
    else:
        library.custom_stars.append(id)
    browse()
    if not library.save():
        error("收藏保存失败")

func start_map(id: String):
    var issue := Store.Rules.issue(Store.read(id))
    if issue:
        error(issue)
        return
    var old: String = library.custom
    library.custom = id
    if not library.save():
        library.custom = old
        error("无法保存项目选择")
        return
    launch.emit()

func current_name() -> String:
    if library.custom!="":
        var data := Store.read(library.custom)
        if data:
            return data.title
    return Library.TITLES[library.current]
