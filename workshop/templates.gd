extends RefCounted

const TITLES = ["空白场景","默认训练室","开放平台"]
# Keep the legacy template IDs for existing projects.
const ROOM_SIZE = Vector3(60,60,40) # Workshop X, Y, Z

static func build(world: Node3D, _template: int) -> Node3D:
    var env := WorldEnvironment.new()
    env.environment = sky_environment()
    world.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-58,18,0)
    sun.light_energy = 0.38
    world.add_child(sun)
    var objects := Node3D.new()
    world.add_child(objects)
    return objects

static func sky_environment() -> Environment:
    var e := Environment.new()
    e.background_mode = Environment.BG_SKY
    e.sky = Sky.new()
    var sky := ProceduralSkyMaterial.new()
    sky.sky_top_color = Color("285581")
    sky.sky_horizon_color = Color("b5d2e5")
    sky.ground_horizon_color = sky.sky_horizon_color
    sky.ground_bottom_color = Color("374c68")
    e.sky.sky_material = sky
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color.WHITE
    e.ambient_light_energy = 0.85
    return e

static func initial(template: int) -> Array:
    var blocks := []
    if template==1:
        var x := ROOM_SIZE.x
        var y := ROOM_SIZE.y
        var h := ROOM_SIZE.z
        blocks = [["地板",[0,-0.1,0],[x,0.2,y]],["天花板",[0,h+0.1,0],[x,0.2,y]],
            ["前墙",[0,h/2,-y/2-0.1],[x,h,0.2]],["后墙",[0,h/2,y/2+0.1],[x,h,0.2]],
            ["左墙",[-x/2-0.1,h/2,0],[0.2,h,y]],["右墙",[x/2+0.1,h/2,0],[0.2,h,y]]]
    elif template==2:
        blocks = [["平台",[0,-0.2,0],[40,0.4,40]]]
    var result := []
    for row in blocks:
        result.append({"id":result.size()+1,"kind":8,"title":row[0],"pos":row[1],"size":row[2]})
    return result
