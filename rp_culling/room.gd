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
                print("%s enter" % portal)
            connected_room.check_portals(camera, next_frustum)
        elif connected_room.visible:
            connected_room.hide()
            print("%s exit" % portal)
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
    var distance: float = -INF
    for corner in corners:
        var local_corner := camera.to_local(corner)
        if local_corner.x < min_x:
            min_x = local_corner.x
        if local_corner.x > max_x:
            max_x = local_corner.x
        if local_corner.y < min_y:
            min_y = local_corner.y
        if local_corner.y > max_y:
            max_y = local_corner.y
        if local_corner.z > distance:
            distance = local_corner.z

    # Back to global space
    var bottom_left := camera.to_global(Vector3(min_x, min_y, distance))
    var top_left := camera.to_global(Vector3(min_x, max_y, distance))
    var top_right := camera.to_global(Vector3(max_x, max_y, distance))
    var bottom_right := camera.to_global(Vector3(max_x, min_y, distance))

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

    # # Additional clip check after frustum check
    # var ss_corners := _get_screen_space_box(portal.get_corners(), camera)
    # var corners_min := ss_corners[0]
    # var corners_max := ss_corners[1]
    # if (
    #     (clip_min.x > corners_min.x && clip_min.x > corners_max.x)
    #     or (clip_max.x < corners_min.x && clip_max.x < corners_max.x)
    #     or (clip_min.y > corners_min.y && clip_min.y > corners_max.y)
    #     or (clip_max.y < corners_min.y && clip_max.y < corners_max.y)
    # ):
    #     return []
    # return ss_corners

## TODO
# static func _get_screen_space_box(points: Array[Vector3], camera: Camera3D) -> Array[Vector2]:
#     var resolution: Vector2i = camera.get_viewport().size
#     var x_min: float = resolution.x
#     var x_max: float = 0.0
#     var y_min: float = resolution.y
#     var y_max: float = 0.0
#     for point in points:
#         var unprojected := camera.unproject_position(point)
#         if unprojected.x < x_min:
#             x_min = unprojected.x
#         if unprojected.x > x_max:
#             x_max = unprojected.x
#         if unprojected.y < y_min:
#             y_min = unprojected.y
#         if unprojected.y > y_max:
#             y_max = unprojected.y
#     return [
#         Vector2(x_min, y_min), Vector2(x_max, y_max)
#     ]
