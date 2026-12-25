extends Control

var values := []
var column := 0

func _draw():
    if not values:
        return
    draw_style_box(preload("res://workshop/widgets.gd").skin(Color("14283f"),0,10),Rect2(Vector2.ZERO,size))
    var font := get_theme_default_font()
    var high := 100.0 if column==1 else 1.0
    var low := 0.0
    for row in values:
        high = maxf(high,row[column])
        low = minf(low,row[column])
    var scale_y := (size.y-78)/(high-low)
    var zero := 35+high*scale_y
    var pitch := (size.x-32)/values.size()
    draw_line(Vector2(16,zero),Vector2(size.x-16,zero),Color("50718e"))
    for i in values.size():
        var v: float = values[i][column]
        var x := 16+i*pitch
        var y := zero-v*scale_y
        var tint := Color("ffa672") if column==2 or v<0 else Color("61d5ff")
        draw_rect(Rect2(x+pitch*0.23,minf(y,zero),pitch*0.54,maxf(1,absf(zero-y))),tint)
        draw_string(font,Vector2(x,y-7 if v>=0 else y+16),("%.1f%%"%v if column==1 else "%d"%v),HORIZONTAL_ALIGNMENT_CENTER,pitch,14,tint)
        draw_string(font,Vector2(x,size.y-9),"%d–%ds"%[5*i,5*i+5],HORIZONTAL_ALIGNMENT_CENTER,pitch,13,Color("a4bfd8"))
