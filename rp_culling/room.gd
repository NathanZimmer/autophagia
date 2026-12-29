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
            connected_room.check_portals(camera, next_frustum)
        elif connected_room.visible:
            connected_room.hide()
    pass


## TODO
static func _get_next_frustum(
    portal: Portal, camera: Camera3D, frustum: Array[Plane]
) -> Array[Plane]:
    assert(frustum.size() == 6)

    var corners := portal.get_corners().duplicate()
    # Dictionary[Plane, Array[int]]. Maps corner indices that are outside each plane
    var points_by_plane: Dictionary[Plane, Array] = {}
    for plane in frustum:
        var points_over_plane := range(4).filter(
            func(j: int) -> bool: return plane.is_point_over(corners[j])
        )
        # If all points fall outside a plane, the object is not in the frustum
        if points_over_plane.size() == 4:
            return []
        points_by_plane[plane] = points_over_plane

    points_by_plane.erase(frustum[0])  # Remove near
    points_by_plane.erase(frustum[1])  # Remove far
    for plane in points_by_plane:
        var points_over_plane := points_by_plane[plane]
        for i: int in points_over_plane:
            # Adjacent points on the inside of this plane
            var adj_points := [wrap(i + 1, 0, 4), wrap(i - 1, 0, 4)].filter(
                func(j: int) -> bool: return j not in points_over_plane
            )
            if not adj_points:
                corners[i] = plane.project(corners[i])
            else:
                var new_corner: Variant = plane.intersects_segment(corners[i], corners[adj_points[0]])
                if not new_corner:
                    print("Uh oh.")
                    continue
                corners[i] = new_corner

    # Get dims in camera's basis
    var min_x: float = INF
    var max_x: float = -INF
    var min_y: float = INF
    var max_y: float = -INF
    var min_z: float = INF
    var min_w: float = INF
    for corner in corners:
        var view_corner := camera.to_local(corner)
        var clip_corner := camera.get_camera_projection() * Vector4(view_corner.x, view_corner.y, view_corner.z, 1.0)
        var ndc_corner := Vector3(
            clip_corner.x / clip_corner.w,
            clip_corner.y / clip_corner.w,
            clip_corner.z / clip_corner.w,
        )
        if ndc_corner.x < min_x:
            min_x = ndc_corner.x
        if ndc_corner.x > max_x:
            max_x = ndc_corner.x
        if ndc_corner.y < min_y:
            min_y = ndc_corner.y
        if ndc_corner.y > max_y:
            max_y = ndc_corner.y
        if ndc_corner.z < min_z:
            min_z = ndc_corner.z
        if clip_corner.w < min_w:
            min_w = clip_corner.w

    # Clamp values
    if min_z > -1:
        # In NDC, 0 is far and -1 is near
        min_z = -1
    if min_w > camera.near:
        min_w = camera.near

    var ndc_to_global := func(x: float, y: float, z: float, w: float) -> Vector3:
        var temp_v4 := camera.get_camera_projection().inverse() * Vector4(x * w, y * w, z * w, w)
        return camera.to_global(Vector3(temp_v4.x, temp_v4.y, temp_v4.z))

    # Back to global space
    var bottom_left: Vector3 = ndc_to_global.call(min_x, min_y, min_z, min_w)
    var top_left: Vector3 = ndc_to_global.call(min_x, max_y, min_z, min_w)
    var top_right: Vector3 = ndc_to_global.call(max_x, max_y, min_z, min_w)
    var bottom_right: Vector3 = ndc_to_global.call(max_x, min_y, min_z, min_w)

    _draw_debug_outline(corners, camera, Color.BLUE)
    _draw_debug_outline([bottom_left, top_left, top_right, bottom_right], camera)

    # Don't recalculate near and far planes, as they stay the same. Other planes are calculated by
    # passing 3 points in clockwise order (places the normal pointing out)
    # var new_left := (
    #     frustum[2]
    #     if frustum[2].is_point_over(top_left)
    #     else Plane(top_left, camera.global_position, bottom_left)
    # )
    # var new_top := (
    #     frustum[3]
    #     if frustum[3].is_point_over(top_right)
    #     else Plane(top_right, camera.global_position, top_left)
    # )
    # var new_right := (
    #     frustum[4]
    #     if frustum[4].is_point_over(bottom_right)
    #     else Plane(bottom_right, camera.global_position, top_right)
    # )
    # var new_bottom := (
    #     frustum[5]
    #     if frustum[5].is_point_over(bottom_left)
    #     else Plane(bottom_left, camera.global_position, bottom_right)
    # )
    var new_left := Plane(top_left, camera.global_position, bottom_left)
    var new_top := Plane(top_right, camera.global_position, top_left)
    var new_right := Plane(bottom_right, camera.global_position, top_right)
    var new_bottom := Plane(bottom_left, camera.global_position, bottom_right)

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
