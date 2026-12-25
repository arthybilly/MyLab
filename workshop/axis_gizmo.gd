extends Control

var camera: Camera3D

func _draw():
    var c := Vector2(54,54)
    draw_circle(c,51,Color("0d2037bb"),true,-1,true)
    var inv := camera.basis.inverse()*preload("res://workshop/coordinates.gd").FRAME
    var order := [0,1,2]
    order.sort_custom(func(a,b): return inv[a].z<inv[b].z)
    for i in order:
        var axis: Vector3 = inv[i]
        var d := Vector2(axis.x,-axis.y)*34
        var tint := Color(["ff7076","65e7a0","60adff"][i])
        draw_line(c-d,c,tint.darkened(0.38),1.6,true)
        draw_circle(c-d,3,tint.darkened(0.38),true,-1,true)
        draw_line(c,c+d,tint,2.5,true)
        draw_circle(c+d,10,tint,true,-1,true)
        draw_string(ThemeDB.fallback_font,c+d+Vector2(-10,5),"XYZ"[i],HORIZONTAL_ALIGNMENT_CENTER,20,14,Color("102237"))
