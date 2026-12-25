extends CenterContainer

signal watch
signal leave
signal replay(record,config)
signal again
signal home
const UI = preload("res://workshop/widgets.gd")
const Records = preload("res://scripts/records.gd")
const Trend = preload("res://ui/trend.gd")
const C = UI.ACCENT
const D = UI.MUTED
const GOLD = Color("ffcb75")
var box: BoxContainer
var rows := []
var group := ""
var project
var title := ""
var latest := {}
var replay_stream := {}
var view := ""
var duration := 60
var group_keys := {}
var scope := 0
var metric := 0
var span := 0
var order := 0
var period := 0
var min_score := 0
var page_index := 0
var status := ""
var restart_key := ""
var active := {}

func _ready():
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var frame := UI.panel(self,Color("0e1b2c"),24,18)
    frame.custom_minimum_size = Vector2(990,630)
    box = UI.box(frame,false,12)

func open(id,config: Dictionary,result:={},key:="",stream:={}):
    replay_stream = stream
    project = id
    title = config.title if id is String else Records.Lib.TITLES[id]
    duration = 30 if Records.duration_of(id,config)==30 else 60
    for seconds in [30,60]:
        var variant := config.duplicate(true)
        if id is String and variant.has("training"):
            variant.training.duration = seconds
        else:
            variant.duration = seconds
        group_keys[seconds] = Records.group(id,variant)
    group = group_keys[duration]
    rows = Records.list_runs(id)
    latest = result
    restart_key = key
    scope = 0
    metric = 0
    span = 0
    order = 0
    period = 0
    min_score = 0
    page_index = 0
    status = ""
    if result:
        if not result.file:
            rows.append(result)
        summary(result)
    else:
        history()

func clear(next: String):
    if next!="done":
        replay_stream = {}
    view = next
    for n in box.get_children():
        box.remove_child(n)
        n.queue_free()

func stretch(node: Control):
    node.size_flags_horizontal = SIZE_EXPAND_FILL
    return node

func heading(text: String):
    var h := UI.box(box,true,16)
    UI.button(h,"‹  返回",back)
    UI.label(h,text,23)
    var name_label: Label = stretch(UI.label(h,title,17,C))
    name_label.clip_text = true
    name_label.tooltip_text = title
    return h

func back():
    match view:
        "delete","params": summary(active,true)
        "detail": history()
        "history":
            if latest:
                summary(latest)
            else:
                leave.emit()
        _: home.emit()

func chart(data: Array, key: String, limit: int, height: int,host: Control=null):
    var bg := UI.panel(host if host else box,Color("14283f"),10,10)
    var stack := UI.box(bg,false,2)
    var h := UI.box(stack,true,15)
    stretch(UI.label(h,"最近 %d 次"%mini(data.size(),limit) if data else "成绩趋势",15,D))
    UI.label(h,"●  "+("得分" if key=="score" else "命中率 / 跟枪率"),14,C)
    UI.label(h,"—  5 次移动平均",14,Color("85e2b3"))
    UI.label(h,"- -  筛选范围最佳",14,GOLD)
    var plot := Trend.new()
    stack.add_child(plot)
    plot.custom_minimum_size.y = height
    plot.setup(data,key,limit)

func stats(items: Array):
    var h := UI.box(box,true,10)
    for pair in items:
        var stack := UI.box(stretch(UI.panel(h,Color("192e46"),10,9)),false,2)
        UI.label(stack,str(pair[1]),21,C).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        UI.label(stack,pair[0],14,D).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func summary(r: Dictionary,detail:=false):
    active = r
    clear("detail" if detail else "done")
    var h = heading("成绩详情" if detail else "训练结算")
    UI.label(h,r.date+"    /    %.2f 秒"%r.time,15,D)
    var data := rows.filter(func(a): return a.group==r.group and a.stamp<=r.stamp)
    if not data:
        data = [r]
    var best := 0
    var total := 0.0
    for a in data:
        if a.stamp<r.stamp:
            best = maxi(a.score,best)
    for a in data.slice(-10):
        total += a.score
    var hero := UI.box(box,true,18)
    UI.label(hero,"%d 分"%r.score,42,C)
    if data.size()>1:
        UI.label(hero,"较上次  %+d"%[r.score-data[-2].score],16,D)
    stretch(UI.label(hero,"首次完成" if data.size()==1 else ("新纪录！" if r.score>best else ""),18,GOLD))
    UI.label(hero,"同配置最佳   %d      近 %d 次平均   %.1f"%[maxi(best,r.score),mini(data.size(),10),total/mini(data.size(),10)],16)
    var items := []
    if r.click:
        items = [["命中率","%.2f%%"%r.rate],["命中 / 射击","%d / %d"%[r.hits,r.shots]],["最高连击",r.combo],["平均击中间隔","%.3f s"%r.interval if r.hits>1 else "—"],["每秒命中","%.2f"%(r.hits/maxf(.001,r.time))]]
    if r.track:
        if r.click:
            items += [["跟枪率","%.2f%%"%(100*r.contact/maxf(.001,r.time))]]
        else:
            items = [["跟枪率","%.2f%%"%r.rate],["命中时长","%.2f s"%r.contact],["最长连续","%.2f s"%r.longest],["平均连续","%.2f s"%r.average],["脱靶次数",r.breaks]]
    if r.id is String:
        items.append(["击毁",r.destroyed])
    if r.has("reaction"):
        items.append(["平均反应","%.0f ms"%r.reaction if r.hits else "—"])
    if r.has("switches"):
        items.append(["完成切换",r.switches])
    stats(items)
    UI.label(box,r.summary+"    /    灵敏度 %s    FOV %s    /    配置 %s"%[r.aim.sens,r.aim.fov,r.group.left(6)],15,D)
    if r.has("early"):
        UI.label(box,"抢跑  %d 次      最快反应  %s      最慢反应  %s"%[r.early,"%.0f ms"%r.fastest if r.hits else "—","%.0f ms"%r.slowest if r.hits else "—"],16,C)
    var plot_height := 177 if r.has("early") else 210
    if r.has("slices"):
        var plots := VBoxContainer.new()
        box.add_child(plots)
        show_slices(plots,r,data,plot_height,0)
    else:
        chart(data,"score",10,plot_height)
    UI.grow(spacer())
    var foot := UI.box(box,true,10)
    if not detail and replay_stream:
        UI.button(foot,"训练回放",watch.emit)
        UI.label(foot,"仅本次结算可看，离开后自动清除",14,D)
    if detail:
        UI.danger(UI.button(foot,"删除记录",confirm))
        UI.button(foot,"查看参数",params)
        stretch(UI.label(foot,status,14,GOLD))
        UI.button(foot,"按历史参数训练",train,true)
    else:
        UI.button(foot,"返回主页",home.emit)
        stretch(UI.label(foot,"" if r.file else "成绩未保存，请检查磁盘空间或写入权限",15,GOLD))
        UI.button(foot,"历史成绩",history)
        UI.button(foot,"再次训练   "+restart_key,again.emit,true)

func show_slices(host: Control,r: Dictionary,data: Array,height: int,index: int):
    for n in host.get_children():
        host.remove_child(n)
        n.queue_free()
    var bar := UI.box(host,true,8)
    stretch(UI.label(bar,"分段表现   /   每 5 秒" if index<3 else "历史趋势",16,C))
    var labels := ["得分","命中率" if r.click else "跟枪率","空枪" if r.click else "脱靶","历史趋势"]
    for i in 4:
        UI.button(bar,labels[i],show_slices.bind(host,r,data,height,i),i==index)
    if index==3:
        chart(data,"score",10,height-43,host)
    else:
        var graph := preload("res://ui/splits.gd").new()
        host.add_child(graph)
        graph.custom_minimum_size.y = height
        graph.values = r.slices
        graph.column = index

func spacer() -> Control:
    var node := Control.new()
    box.add_child(node)
    return node

func pick(h: Control,field: String,choices: Array):
    var b := OptionButton.new()
    h.add_child(b)
    b.add_theme_font_size_override("font_size",15)
    b.add_theme_stylebox_override("normal",UI.skin(Color("233b53"),8,6))
    for item in choices:
        b.add_item(item)
    b.select(get(field))
    b.item_selected.connect(func(i):
        set(field,i)
        page_index = 0
        status = ""
        history())

func history():
    clear("history")
    var h = heading("历史成绩")
    pick(h,"scope",["当前配置","全部配置"])
    pick(h,"period",["全部日期","今天","近 7 天","近 30 天"])
    pick(h,"metric",["得分","命中率 / 跟枪率"])
    pick(h,"span",["近 10 次","近 30 次","近 50 次","全部次数"])
    var today := Time.get_date_string_from_system()
    var midnight := Time.get_unix_time_from_datetime_string(today+"T00:00:00")
    var data := []
    var seconds := 0.0
    var today_count := 0
    var today_time := 0.0
    var total := 0.0
    var peak := 0
    for r in rows:
        if r.get("duration",60)!=duration:
            continue
        if (scope==0 and r.group!=group) or r.score<min_score:
            continue
        if period and Time.get_unix_time_from_datetime_string(r.date.replace(" ","T"))<midnight-[0,0,6,29][period]*86400:
            continue
        data.append(r)
        seconds += r.time
        total += r.score
        peak = maxi(peak,r.score)
        if r.date.begins_with(today):
            today_count += 1
            today_time += r.time
    stats([["最佳得分",peak],["平均得分","%.1f"%(total/maxi(1,data.size()))],["训练次数",data.size()],["累计用时","%.1f 分钟"%(seconds/60)],["今日次数",today_count],["今日用时","%.1f 分钟"%(today_time/60)]])
    chart(data,["score","rate"][metric],[10,30,50,data.size()][span],126)
    var tools := UI.box(box,true,8)
    pick(tools,"order",["最新优先","最早优先","最高分优先","最低分优先"])
    UI.label(tools,"最低分",14,D)
    var spin := SpinBox.new()
    tools.add_child(spin)
    spin.max_value = 100000000
    spin.value = min_score
    spin.custom_minimum_size.x = 108
    UI.button(tools,"筛选",func():
        spin.apply()
        min_score = int(spin.value)
        page_index = 0
        history())
    var note: Label = stretch(UI.label(tools,status,13,GOLD))
    note.clip_text = true
    note.tooltip_text = status
    UI.button(tools,"导出 CSV",export_rows.bind(data)).disabled = data.is_empty()
    if order==0:
        data.reverse()
    elif order>=2:
        data.sort_custom(func(a,b): return a.score>b.score if order==2 else a.score<b.score)
    var pages := maxi(1,ceili(data.size()/4.0))
    page_index = mini(page_index,pages-1)
    var stack := UI.box(box,false,3)
    stack.size_flags_vertical = SIZE_EXPAND_FILL
    for r in data.slice(page_index*4,page_index*4+4):
        var row := UI.box(stack,true,15)
        UI.label(row,r.date,15,D).custom_minimum_size.x = 172
        UI.label(row,"%d 分"%r.score,16,C).custom_minimum_size.x = 105
        UI.label(row,("命中 " if r.click else "跟枪 ")+"%.2f%%"%r.rate,15).custom_minimum_size.x = 114
        var desc: Label = stretch(UI.label(row,"%.2f 秒   ·   %s    /    %s"%[r.time,r.summary,r.group.left(6)],14,D))
        desc.clip_text = true
        desc.tooltip_text = desc.text
        UI.button(row,"详情",summary.bind(r,true)).disabled = not r.file
    var foot := UI.box(box,true,12)
    for seconds_option in [30,60]:
        UI.button(foot,"%d 秒"%seconds_option,select_duration.bind(seconds_option),duration==seconds_option)
    stretch(UI.label(foot,("跨配置成绩难度可能不同" if scope else "配置 "+group.left(6)),14,D))
    UI.button(foot,"上一页",turn.bind(-1)).disabled = page_index==0
    UI.label(foot,"%d / %d"%[page_index+1,pages],15)
    UI.button(foot,"下一页",turn.bind(1)).disabled = page_index+1==pages

func select_duration(seconds: int):
    duration = seconds
    page_index = 0
    group = group_keys[duration]
    history()

func turn(delta: int):
    page_index += delta
    history()

func export_rows(data: Array):
    var path := Records.export_csv(data)
    status = "已导出到成绩目录" if path else "导出失败"
    if path:
        OS.shell_show_in_file_manager(path)
    history()

func confirm():
    clear("delete")
    heading("删除记录")
    UI.label(box,"永久删除 %s 的 %d 分成绩和本局参数？此操作无法撤销。"%[active.date,active.score],18)
    var h := UI.box(box,true)
    UI.button(h,"取消",back)
    UI.danger(UI.button(h,"确认删除",remove_record))

func remove_record():
    if DirAccess.remove_absolute(active.file)==OK:
        rows.erase(active)
        if latest==active:
            latest = {}
        status = "记录已删除"
    else:
        status = "无法删除记录"
    history()

func train():
    var config := Records.snapshot(active)
    if config:
        replay.emit(active,config)
    else:
        status = "参数文件无法读取"
        summary(active,true)

func params():
    clear("params")
    heading("本局参数")
    var details := TextEdit.new()
    box.add_child(details)
    UI.grow(details)
    details.editable = false
    details.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    var d := Records.snapshot(active)
    var a: Dictionary = active.aim
    var lines := PackedStringArray(["瞄准设置","灵敏度 %s    水平倍率 %s    垂直倍率 %s    DPI %s    FOV %s°"%[a.sens,a.horizontal,a.vertical,a.dpi,a.fov],""])
    if d.is_empty():
        lines.append("参数文件无法读取")
    elif active.id is String:
        lines.append("地图设置    %d 秒    倒计时 %s 秒    空枪扣 %s 分"%[d.training.duration,d.training.countdown,d.training.miss_cost])
        for o in d.objects:
            if o.role!="target":
                continue
            var r: Dictionary = o.rules
            var mode := Records.Store.Rules.mode(d.training,r)
            var scoring := ("每发 %s 分"%r.per_hit if mode<2 else "每秒 %s 分"%r.per_second)+"    击毁奖励 %s"%r.bonus
            lines.append("%s    %s    %s"%[o.title,Records.Store.Rules.MODES[mode],scoring if r.scored else "不计分"])
    elif active.id>=5:
        lines.append(active.title+"    "+active.summary)
        for k in Records.Lib.SPECIAL[active.id]:
            if (active.id==6 and ((k=="angle" and d.random_angle) or (k in ["angle_min","angle_max"] and not d.random_angle))) or (active.id==7 and k in ["width","height"] and not d.random_pos):
                continue
            var value := str(d[k])
            if d[k] is bool:
                value = "开启" if d[k] else "关闭"
            lines.append(Records.Lib.FIELDS[k][0]+"    "+value)
    else:
        lines.append("训练设置    %d 秒    倒计时 %s 秒"%[d.duration,d.countdown])
        lines.append(("胶囊体    总高 %s m"%d.body_height if d.capsule else ("圆形平面" if d.flat else "球体"))+"    "+active.summary)
        if active.id!=1:
            lines.append("水平范围 ±%s m"%d.width)
        if active.id in [1,2,3]:
            lines.append("垂直范围 ±%s m"%d.height)
        if active.id==3:
            lines.append(("规则网格" if d.grid else "随机分布")+"    最小边缘间距 %s m"%d.space)
        else:
            lines.append("按住左键追踪" if d.hold else "自动追踪")
            lines.append(["平滑随机","急停变向","混合运动"][d.movement] if active.id==2 else ("随机变向" if d.reverse else "边界折返"))
            if active.id==2 or d.reverse:
                lines.append("变向间隔 %s 秒"%d.interval)
            if active.id==4:
                lines.append("随机跳高 %s – %s m"%[d.low,d.high] if d.random_jump else "固定跳高 %s m"%d.jump)
                lines.append("重力 %s m/s²    跳跃间隔 %s – %s 秒"%[d.gravity,d.gap_min,d.gap_max])
    details.text = "\n".join(lines)+"\n\n完整配置数据\n"+JSON.stringify({"aim":a,"project":d},"  ")
