extends VBoxContainer

signal changed(values: Dictionary)
const Rules = preload("res://workshop/training_rules.gd")
const UI = preload("res://workshop/widgets.gd")
var fields := {}
var rows := {}
var values := {}
var updating := false
var section: Control
var map := {}
var summary: Label
var is_map := false

func fold(title: String,expanded:=false):
    var box := VBoxContainer.new()
    var b := UI.button(self,"",toggle.bind(box,title))
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.add_theme_font_size_override("font_size",14)
    b.text = ("▾  " if expanded else "▸  ")+title
    add_child(box)
    box.visible = expanded
    section = box

func toggle(box,title):
    box.visible = not box.visible
    get_child(box.get_index()-1).text = ("▾  " if box.visible else "▸  ")+title

func add_field(key: String,title: String,choices:=[]):
    var row := UI.box(section,true,3)
    var caption := UI.label(row,title,13,UI.MUTED)
    caption.size_flags_horizontal = SIZE_EXPAND_FILL
    rows[key] = row
    var c: Control
    if choices:
        var option := OptionButton.new()
        for choice in choices:
            option.add_item(choice)
        option.item_selected.connect(set_value.bind(key))
        c = option
    elif values[key] is bool:
        var check := CheckButton.new()
        check.toggled.connect(set_value.bind(key))
        c = check
    elif key=="tint":
        var pick := ColorPickerButton.new()
        pick.edit_alpha = false
        pick.custom_minimum_size = Vector2(88,26)
        pick.popup_closed.connect(func(): set_value(pick.color.to_html(false),key))
        c = pick
    else:
        var number := SpinBox.new()
        number.min_value = 1 if is_map and key=="rpm" else Rules.LIMITS[key][0]
        number.max_value = Rules.LIMITS[key][1]
        number.step = 0.01 if key in ["delay","life","seconds","pulse","eye"] else 1
        number.get_line_edit().add_theme_font_size_override("font_size",14)
        number.custom_minimum_size.x = 96
        number.value_changed.connect(set_value.bind(key))
        c = number
    row.add_child(c)
    c.add_theme_font_size_override("font_size",14)
    fields[key] = c

func setup(data: Dictionary,defaults: Dictionary):
    values = data.duplicate()
    map = defaults
    section = self
    is_map = data.has("duration")
    if is_map:
        add_field("mode","默认判定",Rules.MODES)
        add_field("rpm","连射速度  RPM")
        add_field("duration","训练时间",["30 秒 · 计分","60 秒 · 计分","无限时间 · 不计分"])
        add_field("miss_cost","空枪扣分")
        add_field("countdown","倒计时  秒")
    elif data.has("eye"):
        add_field("eye","视角高度  m")
        UI.label(self,"X 俯仰   ·   Z 朝向   ·   固定站位",13,UI.MUTED)
    else:
        summary = UI.label(self,"",13,UI.ACCENT)
        fold("命中判定",true)
        add_field("mode","判定方式",["继承地图"]+Rules.MODES)
        add_field("rpm","RPM  ·  0 继承")
        add_field("sound","命中音效")
        fold("限时计分")
        add_field("scored","参与计分")
        add_field("per_hit","每发命中得分")
        add_field("per_second","跟枪每秒得分")
        add_field("bonus","击毁奖励")
        fold("反馈与血条")
        add_field("flash","命中变色")
        add_field("tint","命中颜色")
        add_field("pulse","变色时间  秒")
        add_field("bar","显示血条")
        fold("生命值与消失",true)
        add_field("end","消失条件",Rules.ENDINGS)
        add_field("health","最大生命值")
        add_field("damage","单次伤害")
        add_field("dps","每秒伤害")
        add_field("hits","命中次数")
        add_field("seconds","追踪时间  秒")
        add_field("life","存活秒数  ·  0 不限")
        fold("原地重生")
        add_field("respawn","允许重生")
        add_field("delay","延迟  秒")
        add_field("limit","次数  ·  0 不限")
    sync(data,defaults)

func set_value(value,key):
    if updating:
        return
    if key=="mode" and not is_map:
        value -= 1
    if key=="duration":
        value = [30,60,0][value]
    if values[key]==value:
        return
    values[key] = value
    visibility_rules()
    changed.emit(values.duplicate())

func sync(data: Dictionary,defaults: Dictionary):
    updating = true
    map = defaults
    values = data.duplicate()
    for key in fields:
        var c = fields[key]
        var v = values[key]
        if c is SpinBox:
            c.value = v
        elif c is CheckButton:
            c.button_pressed = v
        elif c is ColorPickerButton:
            c.color = Color.from_string(v,Color.GREEN)
        else:
            c.select([30,60,0].find(int(v)) if key=="duration" else int(v)+(1 if key=="mode" and not is_map else 0))
    visibility_rules()
    updating = false

func visibility_rules():
    if not summary:
        return
    var mode := Rules.mode(map,values)
    summary.text = "当前  ·  "+Rules.MODES[mode]+("   %d RPM"%Rules.rpm(map,values) if mode==1 else "")
    rows.per_hit.visible = values.scored and mode<2
    rows.per_second.visible = values.scored and mode>=2
    rows.bonus.visible = values.scored
    rows.rpm.visible = mode==1
    rows.tint.visible = values.flash
    rows.pulse.visible = values.flash
    rows.damage.visible = mode<2
    rows.dps.visible = mode>=2
    rows.hits.visible = values.end==2
    rows.seconds.visible = values.end==3 or values.end==4
    rows.delay.visible = values.respawn
    rows.limit.visible = values.respawn

func flush():
    for c in fields.values():
        if c is SpinBox and c.get_line_edit().has_focus():
            c.apply()
            c.get_line_edit().release_focus()
