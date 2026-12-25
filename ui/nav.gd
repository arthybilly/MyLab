extends RefCounted

static func decorate(b: Button, key: String):
    var main := key == "start"
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.custom_minimum_size.y = 52
    for state in ["normal","hover","pressed","focus"]:
        var box := StyleBoxFlat.new()
        box.set_corner_radius_all(10)
        box.content_margin_left = 60
        box.set_border_width_all(1)
        box.border_color = Color("9cdfff30")
        box.bg_color = Color("48c7ff" if main else "192e45dc")
        if state == "hover":
            box.bg_color = Color("82daff" if main else "254769")
            box.border_color = Color("76d4ff95")
            if key == "exit":
                box.bg_color = Color("533040")
                box.border_color = Color("ff8888")
        elif state == "pressed":
            box.bg_color = Color("32a8db" if main else "10253a")
        elif state == "focus":
            box.draw_center = false
            box.border_color = Color("b3e6ff")
        elif main:
            box.shadow_size = 9
            box.shadow_color = Color("008cff25")
        b.add_theme_stylebox_override(state,box)
        var prop: String = "font_color" if state == "normal" else "font_"+state+"_color"
        b.add_theme_color_override(prop,Color("05233a" if main else "f1f6ff"))
    var ink := Control.new()
    b.add_child(ink)
    ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ink.draw.connect(func(): paint(ink,key))
    b.mouse_entered.connect(animate.bind(ink,1.0))
    b.mouse_exited.connect(animate.bind(ink,0.0))
    b.visibility_changed.connect(func():
        if not b.visible or not b.is_visible_in_tree():
            animate(ink,0.0))

static func animate(ink: Control, value: float):
    if ink.has_meta("motion"):
        ink.get_meta("motion").kill()
    var t := ink.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    ink.set_meta("motion",t)
    t.tween_method(func(v):
        ink.set_meta("progress",v)
        ink.queue_redraw(),float(ink.get_meta("progress",0.0)),value,0.16)

static func paint(ink: Control, key: String):
    var v := float(ink.get_meta("progress",0.0))
    var c := Vector2(30,ink.size.y/2)
    var color := Color("062840" if key=="start" else "87d6ff")
    if key=="exit":
        color = Color("a6c4dc").lerp(Color("ff9797"),v)
    ink.draw_set_transform(c,0,Vector2.ONE*(1.0+0.08*v))
    match key:
        "start":
            ink.draw_colored_polygon(PackedVector2Array([Vector2(-6,-9),Vector2(9,0),Vector2(-6,9)]),color)
        "projects":
            for i in 4:
                ink.draw_rect(Rect2(-9+11*(i%2),-9+11*floori(i/2.0),7,7),color,false,1.7,true)
        "workshop":
            ink.draw_polyline(PackedVector2Array([Vector2(0,-10),Vector2(9,-5),Vector2(9,5),Vector2(0,10),Vector2(-9,5),Vector2(-9,-5),Vector2(0,-10)]),color,1.7,true)
            ink.draw_polyline(PackedVector2Array([Vector2(-9,-5),Vector2.ZERO,Vector2(9,-5)]),color,1.7,true)
            ink.draw_line(Vector2.ZERO,Vector2(0,10),color,1.7,true)
        "settings":
            for i in 3:
                var y := (i-1)*7
                var x := 4 if i==1 else -4
                ink.draw_line(Vector2(-10,y),Vector2(x-3,y),color,1.8,true)
                ink.draw_line(Vector2(x+3,y),Vector2(10,y),color,1.8,true)
                ink.draw_arc(Vector2(x,y),2.6,0,TAU,20,color,1.7,true)
        "exit":
            ink.draw_arc(Vector2(0,1),8.5,-1.0,PI+1.0,40,color,2,true)
            ink.draw_line(Vector2(0,-10),Vector2(0,0),color,2,true)
        "home":
            ink.draw_polyline(PackedVector2Array([Vector2(-10,0),Vector2(0,-9),Vector2(10,0),Vector2(8,0),Vector2(8,9),Vector2(2,9),Vector2(2,2),Vector2(-2,2),Vector2(-2,9),Vector2(-8,9),Vector2(-8,0),Vector2(-10,0)]),color,1.7,true)
    ink.draw_set_transform(Vector2(ink.size.x-28+5*v,c.y))
    ink.draw_polyline(PackedVector2Array([Vector2(-2,-5),Vector2(3,0),Vector2(-2,5)]),color,1.8,true)

