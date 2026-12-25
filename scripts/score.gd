extends RefCounted

var points := 0.0
var hits := 0
var shots := 0
var combo := 0
var best_combo := 0
var first := 0.0
var last := 0.0
var contact := 0.0
var streak := 0.0
var longest := 0.0
var segments := 0
var breaks := 0
var destroyed := 0
var click_mode := false
var track_mode := false

func shot(ok: bool, at: float, reward:=100, penalty:=25):
    shots += 1
    if ok:
        if hits==0:
            first = at
        last = at
        hits += 1
        combo += 1
        best_combo = maxi(combo,best_combo)
        points += reward
    else:
        combo = 0
        points -= penalty

func track(on: bool, dt: float, rate:=100):
    if on:
        if streak==0:
            segments += 1
        streak += dt
        contact += dt
        longest = maxf(longest,streak)
        points += dt*rate
    elif streak>0:
        breaks += 1
        streak = 0.0

func value() -> int:
    return maxi(0,roundi(points))

func percent(time: float) -> float:
    if click_mode:
        return 100.0*hits/maxi(1,shots)
    return 100.0*contact/maxf(0.000001,time)

func result(time: float) -> Dictionary:
    return {"score":value(),"time":time,"rate":percent(time),"click":click_mode,"track":track_mode,
        "hits":hits,"shots":shots,"combo":best_combo,"destroyed":destroyed,
        "interval":(last-first)/maxi(1,hits-1),"contact":contact,"longest":longest,
        "average":contact/maxi(1,segments),"breaks":breaks}
