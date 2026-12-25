extends Control

var rows := []
var values := []
var moving := []
var peak := 0.0
var metric := "score"
var hover := -1
const BLUE = Color("61d5ff")
const GOLD = Color("ffcb75")
const DIM = Color("95b3cd")

func setup(data: Array,key: String,limit: int):
    metric = key
    rows = data.slice(maxi(0,data.size()-limit))
    var total := 0.0
    for i in data.size():
        peak = maxf(peak,data[i][key])
        total += data[i][key]
        if i>=5:
            total -= data[i-5][key]
        if i>=data.size()-rows.size():
            values.append(data[i][key])
            moving.append(total/mini(5,i+1))
    mouse_exited.connect(func(): hover = -1; queue_redraw())

func point(i: int,v: float) -> Vector2:
    var x := 0.5 if rows.size()<2 else float(i)/(rows.size()-1)
    return Vector2(66+(size.x-86)*x,size.y-26-(size.y-46)*v/maxf(1,peak))

func _gui_input(event):
    if event is InputEventMouseMotion and rows:
        hover = clampi(roundi((event.position.x-66)/(size.x-86)*(rows.size()-1)),0,rows.size()-1)
        var r: Dictionary = rows[hover]
        tooltip_text = "%s   ·   %d 分   ·   %.2f%%\n%s\n灵敏度 %s   FOV %s   ·   配置 %s"%[r.date,r.score,r.rate,r.summary,r.aim.sens,r.aim.fov,r.group.left(6)]
        queue_redraw()

func _draw():
    var font := get_theme_default_font()
    if not rows:
        draw_string(font,Vector2(0,size.y/2+6),"完成一次限时训练后，这里会显示成绩趋势",HORIZONTAL_ALIGNMENT_CENTER,size.x,16,DIM)
        return
    for i in 3:
        var v := peak*i/2
        var y := point(0,v).y if peak else lerpf(size.y-26,20,i/2.0)
        draw_dashed_line(Vector2(66,y),Vector2(size.x-20,y),GOLD if i==2 and peak else Color("314761"),1,5)
        draw_string(font,Vector2(0,y+5),("%.0f"%v)+("%" if metric=="rate" else ""),HORIZONTAL_ALIGNMENT_RIGHT,59,13,DIM)
    for i in rows.size():
        var p := point(i,values[i])
        if i:
            draw_line(point(i-1,values[i-1]),p,BLUE,2,true)
            draw_line(point(i-1,moving[i-1]),point(i,moving[i]),Color("85e2b3"),1.5,true)
        if rows.size()<=50 or i==hover:
            draw_circle(p,5 if i==hover else 3,Color.WHITE if i==hover else BLUE,true,-1,true)
        if i==hover:
            draw_line(p,Vector2(p.x,size.y-24),Color("ffffff60"))
    draw_string(font,Vector2(66,size.y-5),rows[0].date.substr(5,11),HORIZONTAL_ALIGNMENT_LEFT,-1,13,DIM)
    if rows.size()>1:
        draw_string(font,Vector2(size.x-180,size.y-5),rows[-1].date.substr(5,11),HORIZONTAL_ALIGNMENT_RIGHT,160,13,DIM)
