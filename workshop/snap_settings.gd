extends RefCounted

const LENGTH = preload("res://workshop/placement.gd").STEPS
const ANGLE = [0,1,5,10,15,30,45,90]

static func apply(value: float, mode: int, index: int, invert: bool) -> float:
    if invert:
        index = 0 if index else [0,5,4,3][mode]
    var interval: float = ANGLE[index] if mode==2 else LENGTH[index]
    return snappedf(value,interval) if interval>0 else value

static func option(parent, caption: String, options: Array, index: int, suffix: String) -> OptionButton:
    var label := preload("res://workshop/widgets.gd").label(parent,caption,14,Color("9cb4cc"))
    label.tooltip_text = caption+"吸附   ·   拖动时按 Ctrl 临时反转"
    var b := OptionButton.new()
    parent.add_child(b)
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size",14)
    for step in options:
        b.add_item("关闭" if step==0 else str(step)+suffix)
    b.select(index)
    return b
