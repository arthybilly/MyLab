extends RefCounted

const ACCENT = Color("62d6ff")
const MUTED = Color("9cb4cc")

static func skin(tint: Color, pad:=0, radius:=0) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = tint
    s.set_content_margin_all(pad)
    s.set_corner_radius_all(radius)
    return s

static func grow(c: Control):
    c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    c.size_flags_vertical = Control.SIZE_EXPAND_FILL
    return c

static func box(parent: Control, horizontal:=false, gap:=8) -> BoxContainer:
    var b: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
    parent.add_child(b)
    b.add_theme_constant_override("separation",gap)
    return b

static func panel(parent: Control, tint: Color, pad:=14, radius:=0) -> PanelContainer:
    var p := PanelContainer.new()
    parent.add_child(p)
    p.add_theme_stylebox_override("panel",skin(tint,pad,radius))
    return p

static func label(parent: Control, title: String, pixels:=16, color:=Color.WHITE) -> Label:
    var l := Label.new()
    parent.add_child(l)
    l.text = title
    l.add_theme_font_size_override("font_size",pixels)
    l.add_theme_color_override("font_color",color)
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return l

static func button(parent: Control, title: String, action:=Callable(), primary:=false) -> Button:
    var b := Button.new()
    parent.add_child(b)
    b.text = title
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size",16)
    for state in ["normal","hover","pressed","disabled"]:
        var fill = {"normal":"233b53","hover":"345675","pressed":"1b3046","disabled":"192b3e"}[state]
        if primary:
            fill = {"normal":"59d2ff","hover":"90e3ff","pressed":"39b2e7","disabled":"192b3e"}[state]
            b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("082239"))
        var s := skin(Color(fill),7,6)
        s.content_margin_left = 14
        s.content_margin_right = 14
        b.add_theme_stylebox_override(state,s)
    if action.is_valid():
        b.pressed.connect(action)
    else:
        b.disabled = true
        b.tooltip_text = "此功能将在后续阶段开放"
    return b


static func danger(b: Button) -> Button:
    for state in ["normal","hover","pressed"]:
        var bg := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
        bg.bg_color = Color({"normal":"752f40","hover":"ac3848","pressed":"612534"}[state])
        b.add_theme_stylebox_override(state,bg)
    b.add_theme_color_override("font_color",Color("ffe4e6"))
    return b
