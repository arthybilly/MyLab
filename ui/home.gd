extends Control

signal selected(key: String)
var stack := VBoxContainer.new()
var current: Label
var version := Label.new()
var update_link := LinkButton.new()

func caption(parent: Control, title: String, pixels: int, color: Color) -> Label:
    var label := Label.new()
    parent.add_child(label)
    label.text = title
    label.add_theme_font_size_override("font_size", pixels)
    label.add_theme_color_override("font_color", color)
    return label

func _ready():
    add_child(stack)
    stack.add_theme_constant_override("separation",12)
    var logo := HBoxContainer.new()
    stack.add_child(logo)
    logo.add_theme_constant_override("separation",16)
    var icon := TextureRect.new()
    logo.add_child(icon)
    icon.texture = preload("res://branding/MyLab.png")
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.custom_minimum_size.x = 56
    var brand := caption(logo,"MyLab",58,Color.WHITE)
    brand.add_theme_font_override("font",load("res://ui/brand.tres"))
    caption(stack,"A I M    T R A I N I N G",14,Color("75d6ff")).custom_minimum_size.y = 46
    var entries := {"start":"开始游戏","projects":"项目选择","workshop":"创意工坊","settings":"游戏设置","exit":"退出游戏"}
    for key in entries:
        var b := Button.new()
        stack.add_child(b)
        b.custom_minimum_size = Vector2(314,54)
        b.text = entries[key]
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.add_theme_font_size_override("font_size",20)
        preload("res://ui/nav.gd").decorate(b,key)
        b.pressed.connect(selected.emit.bind(key))
    current = caption(stack,"      当前项目     /     水平跟枪",15,Color("aed0e7"))
    current.draw.connect(func(): current.draw_circle(Vector2(6,26),4,Color("54d5ff"),true,-1,true))
    current.custom_minimum_size.y = 52
    current.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    add_child(update_link)
    update_link.hide()
    update_link.add_theme_color_override("font_color",Color("75d6ff"))
    update_link.add_theme_font_size_override("font_size",16)
    update_link.pressed.connect(selected.emit.bind("updates"))
    add_child(version)
    version.text = "V" + ProjectSettings.get_setting("application/config/version")
    version.add_theme_font_size_override("font_size",15)
    version.modulate = Color("c1d5e7")
    resized.connect(arrange)
    stack.minimum_size_changed.connect(arrange)
    arrange()

func arrange():
    stack.size = stack.get_combined_minimum_size()
    stack.position = Vector2(size.x*0.095,(size.y-stack.size.y)*0.5).round()
    update_link.position = Vector2(size.x-330,size.y-50)
    version.position = Vector2(size.x-80,size.y-49)



