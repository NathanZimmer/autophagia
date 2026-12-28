class_name Room extends Node3D
## TODO

## TODO
@export var _starting_room := false

var _portals: Array[Portal]
var _active := false


func _ready() -> void:
    _portals.assign(find_children("*", "Portal", true))
    for portal in _portals:
        portal.room_entered.connect(func() -> void: _active = true)
        portal.room_exited.connect(func() -> void: _active = false)

    if _starting_room:
        _active = true
    else:
        hide()


func _process(_delta: float) -> void:
    if _active:
        var player_camera := Player.get_camera()
        check_portals(player_camera, player_camera.get_frustum())


## TODO
func check_portals(camera: Camera3D, frustum: Array[Plane]) -> void:
    for portal in _portals:
        var connected_room := portal.get_connected_room()
        var next_frustum := _get_next_frustum(portal, camera, frustum)
        if next_frustum:
            if not connected_room.visible:
                connected_room.show()
                # print("%s enter" % portal)
            connected_room.check_portals(camera, next_frustum)
        elif connected_room.visible:
            connected_room.hide()
            # print("%s exit" % portal)
    pass


## TODO
static func _get_next_frustum(
    portal: Portal, camera: Camera3D, frustum: Array[Plane]
) -> Array[Plane]:
    assert(frustum.size() == 6)

    var corners := portal.get_corners()
    for plane in frustum:
        # If all points fall outside one of the planes, the object is not in the frustum
        if range(4).all(func(i: int) -> bool: return plane.is_point_over(corners[i])):
            return []

    # Get dims in camera's basis
    var min_x: float = INF
    var max_x: float = -INF
    var min_y: float = INF
    var max_y: float = -INF
    var min_w: float = INF
    # TODO: Replace clip projection + camera project/unproject calls with NDC projection
    for corner in corners:
        var view_corner := camera.to_local(corner)
        var clip_corner := camera.get_camera_projection() * Vector4(view_corner.x, view_corner.y, view_corner.z, 1.0)
        if clip_corner.w < min_w:
            min_w = clip_corner.w
        # var ndc_corner := Vector3(
        #     clip_corner.x / clip_corner.w,
        #     clip_corner.y / clip_corner.w,
        #     clip_corner.z / clip_corner.w,
        # )
        # if ndc_corner.x < min_x:
        #     min_x = ndc_corner.x
        # if ndc_corner.x > max_x:
        #     max_x = ndc_corner.x
        # if ndc_corner.y < min_y:
        #     min_y = ndc_corner.y
        # if ndc_corner.y > max_y:
        #     max_y = ndc_corner.y
        # if ndc_corner.z < min_z:
        #     # In NDC, 0 is far and -1 is near
        #     min_z = max(-1, ndc_corner.z)
        # if clip_corner.w < w:
        #     w = clip_corner.w

        var ss_corner := camera.unproject_position(corner)
        if ss_corner.x < min_x:
            min_x = ss_corner.x
        if ss_corner.x > max_x:
            max_x = ss_corner.x
        if ss_corner.y < min_y:
            min_y = ss_corner.y
        if ss_corner.y > max_y:
            max_y = ss_corner.y
    if min_w > camera.near:
        min_w = camera.near

    # print(min_w)
    # print((camera.global_position - corners[0]).length())
    # Back to global space
    # Screen space coords start at top left
    var bottom_left := camera.project_position(Vector2(min_x, max_y), min_w)
    var top_left := camera.project_position(Vector2(min_x, min_y), min_w)
    var top_right := camera.project_position(Vector2(max_x, min_y), min_w)
    var bottom_right := camera.project_position(Vector2(max_x, max_y), min_w)
    # var temp_vec4 := camera.get_camera_projection() * Vector4(min_x, min_y, min_z, 1)
    # var bottom_left := camera.to_global(Vector3(temp_vec4.x * w, temp_vec4.y * w, temp_vec4.z * w))
    # temp_vec4 = camera.get_camera_projection() * Vector4(min_x, max_y, min_z, 1)
    # var top_left := camera.to_global(Vector3(temp_vec4.x * w, temp_vec4.y * w, temp_vec4.z * w))
    # temp_vec4 = camera.get_camera_projection() * Vector4(max_x, max_y, min_z, 1)
    # var top_right := camera.to_global(Vector3(temp_vec4.x * w, temp_vec4.y * w, temp_vec4.z * w))
    # temp_vec4 = camera.get_camera_projection() * Vector4(max_x, min_y, min_z, 1)
    # var bottom_right := camera.to_global(Vector3(temp_vec4.x * w, temp_vec4.y * w, temp_vec4.z * w))
    # var bottom_left := camera.project_position(Vector2(min_x, min_y), distance)
    # var top_left := camera.project_position(Vector2(min_x, max_y), distance)
    # var top_right := camera.project_position(Vector2(max_x, max_y), distance)
    # var bottom_right := camera.project_position(Vector2(max_x, min_y), distance)

    _draw_debug_outline(corners, camera, Color.BLUE)
    _draw_debug_outline([bottom_left, top_left, top_right, bottom_right], camera)

    # Don't recalculate near and far planes, as they stay the same. Other planes are calculated by
    # passing 3 points in clockwise order (places the normal pointing out)
    var new_left := (
        frustum[2]
        if frustum[2].is_point_over(top_left)
        else Plane(top_left, camera.global_position, bottom_left)
    )
    var new_top := (
        frustum[3]
        if frustum[3].is_point_over(top_right)
        else Plane(top_right, camera.global_position, top_left)
    )
    var new_right := (
        frustum[4]
        if frustum[4].is_point_over(bottom_right)
        else Plane(bottom_right, camera.global_position, top_right)
    )
    var new_bottom := (
        frustum[5]
        if frustum[5].is_point_over(bottom_left)
        else Plane(bottom_left, camera.global_position, bottom_right)
    )

    return [
        frustum[0],  # Near
        frustum[1],  # Far
        new_left,
        new_top,
        new_right,
        new_bottom,
    ]


static func _draw_debug_outline(corners: Array[Vector3], camera: Camera3D, color := Color.RED) -> void:
    assert(corners.size() == 4)
    var screen_space_corners := corners.map(
        func(c: Vector3) -> Vector2: return camera.unproject_position(c)
    )
    Player.get_debug_control().queue_line(screen_space_corners[0], screen_space_corners[1], color, 1)
    Player.get_debug_control().queue_line(screen_space_corners[1], screen_space_corners[2], color, 1)
    Player.get_debug_control().queue_line(screen_space_corners[2], screen_space_corners[3], color, 1)
    Player.get_debug_control().queue_line(screen_space_corners[3], screen_space_corners[0], color, 1)
