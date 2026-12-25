extends Control

var prefs := {}

func configure(data: Dictionary):
    prefs = data
    modulate.a = data.opacity / 100.0
    queue_redraw()

func _draw():
    if prefs.is_empty():
        return
    var c := size * 0.5
    if prefs.outline:
        paint(c, prefs.edge, prefs.stroke)
    paint(c, prefs.tint, 0.0)

func paint(c: Vector2, color: Color, pad: float):
    var shape: int = prefs.shape
    if shape == 2 or (shape == 3 and prefs.ring):
        draw_arc(c,prefs.gap + prefs.weight*0.5 + 1,0,TAU,96,color,prefs.weight+2*pad,true)
    if shape in [1,3] and prefs.arm > 0:
        for i in 4:
            var d := Vector2.RIGHT.rotated(i*PI/2)
            draw_line(c+d*(prefs.gap-pad),c+d*(prefs.gap+prefs.arm+pad),color,prefs.weight+pad*2,true)
    if shape == 0 or prefs.center:
        draw_circle(c,prefs.radius+pad,color,true,-1,true)
