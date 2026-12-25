extends Camera3D

@export_range(0.01, 1.0, 0.01) var degrees_per_pixel := 0.1
var axes := Vector2.ONE
var release_key := KEY_ALT
const MAX_PITCH := deg_to_rad(89.0)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        if not Input.is_key_pressed(release_key):
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        var delta_angle: Vector2 = event.screen_relative * axes * deg_to_rad(degrees_per_pixel)
        rotation = Vector3(
            clampf(rotation.x - delta_angle.y, -MAX_PITCH, MAX_PITCH),
            wrapf(rotation.y - delta_angle.x, -PI, PI),
            0.0
        )

