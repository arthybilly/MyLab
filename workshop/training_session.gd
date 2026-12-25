extends Node3D

const Score = preload("res://scripts/score.gd")
var score: Score
signal finished
signal cue
signal hit
const Rules = preload("res://workshop/training_rules.gd")
const Factory = preload("res://workshop/geometry_factory.gd")
var raycast := preload("res://workshop/selection.gd").new()
var objects := Node3D.new()
var states := {}
var camera: Camera3D
var data := {}
var elapsed := 0.0
var delay := 0.0
var ended := false
var cooldown := 0.0
var overlay := Control.new()
var previous_auto := false

func build(project: Dictionary, cam: Camera3D, layer: CanvasLayer):
    camera = cam
    data = project.training.duplicate()
    score = Score.new() if int(data.duration) in [30,60] else null
    delay = data.countdown
    add_child(objects)
    var factory := Factory.new()
    factory.configure_room(project.get("large_room",false)==true,project.get("cube_room",false)==true)
    for row in project.objects:
        if row.role=="spawn":
            camera.position = Factory.Item.vec(row.pos)+Vector3.UP*(row.rules.eye-row.size[1]/2)
            camera.rotation_degrees = Factory.Item.vec(row.angles)
            continue
        var obj := factory.create(row)
        if obj.kind==8 and project.template==2:
            var mat := StandardMaterial3D.new()
            mat.albedo_color = Color("4c6176")
            obj.material_override = mat
        obj.initialize(row)
        objects.add_child(obj)
        if obj.role=="target":
            var state := {"obj":obj,"rules":obj.rules,"mode":Rules.mode(data,obj.rules),
                "period":60.0/Rules.rpm(data,obj.rules),"base":obj.material_override.albedo_color,
                "lit":Color.from_string(obj.rules.tint,Color.GREEN),"lives":0,"wait":0.0}
            if score and obj.rules.scored:
                if state.mode<2:
                    score.click_mode = true
                else:
                    score.track_mode = true
            states[obj.uid] = state
            reset_target(state)
    var arena
    for s in states.values():
        if s.obj.motion.type!=0:
            if not arena:
                arena = preload("res://workshop/motion_collision.gd").new()
                arena.build(objects)
            s.motor = preload("res://workshop/motion_controller.gd").new()
            s.motor.setup(s.obj,arena)
            s.obj.position = s.motor.position()
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(overlay)
    layer.move_child(overlay,0)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.draw.connect(draw_bars)
    if delay==0:
        cue.emit()

func _exit_tree():
    if is_instance_valid(overlay):
        overlay.queue_free()

func reset_target(s: Dictionary):
    if s.has("motor"):
        s.motor.reset(s.lives)
        s.obj.position = s.motor.position()
    s.obj.visible = true
    s.obj.material_override.albedo_color = s.base
    s.hp = float(s.rules.health)
    s.age = 0.0
    s.count = 0
    s.total = 0.0
    s.streak = 0.0
    s.contact = false
    s.pulse = 0.0

func disappear(s: Dictionary):
    s.obj.hide()
    s.wait = s.rules.delay if s.rules.respawn and (s.rules.limit==0 or s.lives<s.rules.limit) else -1.0

func aimed() -> int:
    var result := raycast.pick(objects,camera.position,-camera.basis.z)
    if result and result.object.role=="target":
        return result.object.uid
    return -1

func impact(s: Dictionary, damage: float, new_hit: bool):
    if score and s.rules.scored and s.mode<2:
        score.shot(true,elapsed,int(s.rules.per_hit))
    s.hp = maxf(0,s.hp-damage)
    if new_hit:
        s.count += 1
        if s.rules.sound:
            hit.emit()
    if s.rules.flash:
        s.pulse = float(s.rules.pulse)
        s.obj.material_override.albedo_color = s.lit
    check_end(s)

func check_end(s: Dictionary):
    var r: Dictionary = s.rules
    if (r.end==1 and s.hp<=0.00001) or (r.end==2 and s.count>=r.hits) or (r.end==3 and s.total>=r.seconds) or (r.end==4 and s.streak>=r.seconds):
        if score and r.scored:
            score.points += r.bonus
            score.destroyed += 1
        disappear(s)

func shoot() -> bool:
    if ended or delay>0 or get_tree().paused:
        return false
    var id := aimed()
    if id<0:
        if score and score.click_mode and cooldown<=0:
            score.shot(false,elapsed,0,int(data.miss_cost))
            if data.mode==1:
                cooldown = 60.0/data.rpm
        return false
    var s: Dictionary = states[id]
    if s.mode==0 or (s.mode==1 and cooldown<=0):
        if s.mode==1:
            cooldown = s.period
        impact(s,s.rules.damage,true)
        return true
    return false

func _process(dt: float):
    var captured := Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
    advance(dt,captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),captured)

func advance(dt: float, held: bool, captured:=true):
    if ended:
        return
    if delay>0:
        var excess := maxf(0,dt-delay)
        delay = maxf(0,delay-dt)
        if delay==0:
            cue.emit()
        if delay>0:
            return
        dt = excess
    if data.duration>0:
        dt = minf(dt,data.duration-elapsed)
    elapsed += dt
    for s in states.values():
        if s.obj.visible and s.has("motor"):
            s.obj.position = s.motor.advance(dt)
    var id := aimed() if captured else -1
    var firing: bool = held and id>=0 and states[id].mode==1
    var empty_auto: bool = score!=null and score.click_mode and held and id<0 and data.mode==1
    firing = firing or empty_auto
    cooldown -= dt
    if not firing or not previous_auto:
        cooldown = maxf(0,cooldown)
    previous_auto = firing
    if empty_auto:
        while cooldown<=0:
            score.shot(false,elapsed,0,int(data.miss_cost))
            cooldown += 60.0/data.rpm
    if score and score.track_mode:
        var on: bool = id>=0 and states[id].rules.scored and (states[id].mode==2 or (states[id].mode==3 and held))
        var credit := dt
        if on:
            var aimed_state: Dictionary = states[id]
            var rules: Dictionary = aimed_state.rules
            if rules.life>0:
                credit = minf(credit,rules.life-aimed_state.age)
            if rules.end==1:
                credit = minf(credit,aimed_state.hp/float(rules.dps))
            elif rules.end in [3,4]:
                credit = minf(credit,rules.seconds-(aimed_state.total if rules.end==3 else aimed_state.streak))
        score.track(on,maxf(0,credit),int(states[id].rules.per_second) if on else 0)
    var remaining := false
    for s in states.values():
        if not s.obj.visible:
            if s.wait<0:
                continue
            remaining = true
            s.wait -= dt
            if s.wait<=0:
                s.lives += 1
                reset_target(s)
            continue
        remaining = true
        s.age += dt
        if s.rules.life>0 and s.age>=s.rules.life:
            disappear(s)
            continue
        s.pulse = maxf(0,s.pulse-dt)
        if s.pulse==0:
            s.obj.material_override.albedo_color = s.base
        var active: bool = id==s.obj.uid and (s.mode==2 or held)
        if not active:
            s.streak = 0.0
            s.contact = false
            continue
        s.total += dt
        s.streak += dt
        if s.mode>=2:
            impact(s,s.rules.dps*dt,not s.contact)
        elif firing:
            while cooldown<=0 and s.obj.visible:
                cooldown += s.period
                impact(s,s.rules.damage,true)
        s.contact = true
        if s.obj.visible:
            check_end(s)
    overlay.queue_redraw()
    if not remaining or (data.duration>0 and elapsed>=data.duration) or not states.values().any(func(s): return s.obj.visible or s.wait>=0):
        ended = true
        finished.emit()

func draw_bars():
    if not is_inside_tree() or delay>0 or ended:
        return
    for s in states.values():
        if not s.rules.bar or not s.obj.visible or camera.is_position_behind(s.obj.position):
            continue
        var result := raycast.pick(objects,camera.position,camera.position.direction_to(s.obj.position))
        if not result or result.object!=s.obj:
            continue
        var bounds: AABB = s.obj.transform*s.obj.get_aabb()
        var pos := camera.unproject_position(s.obj.position+Vector3.UP*bounds.size.y*0.5)-Vector2(36,14)
        overlay.draw_rect(Rect2(pos,Vector2(72,7)),Color("0c1e32"))
        overlay.draw_rect(Rect2(pos+Vector2.ONE,Vector2(70*s.hp/s.rules.health,5)),Color("5feea5"))
