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
        var visiblity_map := check_portals(player_camera, player_camera.get_frustum())
        for room: Room in visiblity_map.keys():
            room.visible = visiblity_map[room]


## TODO
func check_portals(camera: Camera3D, frustum: Array[Plane]) -> Dictionary[Room, bool]:
    var visiblity_map: Dictionary[Room, bool] = {self: true}
    for portal in _portals:
        var connected_room := portal.get_connected_room()
        var next_frustum := _get_next_frustum(portal, camera, frustum)
        if next_frustum:
            visiblity_map.merge(connected_room.check_portals(camera, next_frustum), true)
        else:
            visiblity_map.merge(connected_room.get_rooms_to_hide(), false)
    return visiblity_map


## TODO
func get_rooms_to_hide() -> Dictionary[Room, bool]:
    var rooms_to_hide: Dictionary[Room, bool] = {self: false}
    if not visible:
        return rooms_to_hide
    for portal in _portals:
        var connected_room := portal.get_connected_room()
        if not connected_room.visible:
            continue
        if connected_room not in rooms_to_hide:
            rooms_to_hide.merge(connected_room.get_rooms_to_hide())
    return rooms_to_hide


## TODO
static func _get_next_frustum(
    portal: Portal, camera: Camera3D, frustum: Array[Plane]
) -> Array[Plane]:
    assert(frustum.size() == 6)

    if (portal.global_basis.z * portal._entry_direction).dot(camera.global_position - portal.global_position) < 0:
        return []

    var corners: Array[Vector3] = portal.get_corners().duplicate()
    for plane in frustum:
        var i := 0
        var size := corners.size()
        var num_over_plane := 0
        while i < size:
            if not plane.is_point_over(corners[i]):
                i += 1
                continue

            num_over_plane += 1
            # If all points are outside a plane, object is not in the frustum
            if num_over_plane == size:
                return []

            var new_left_point: Variant = plane.intersects_segment(
                corners[i], corners[wrap(i - 1, 0, corners.size())]
            )
            var new_right_point: Variant = plane.intersects_segment(
                corners[i], corners[wrap(i + 1, 0, corners.size())]
            )

            var new_points: Array[Vector3] = []
            if new_left_point:
                new_points.append(new_left_point)
            if new_right_point:
                new_points.append(new_right_point)

            if new_points.size() == 0:
                corners.remove_at(i)
            if new_points.size() >= 1:
                corners[i] = new_points[0]
                i += 1
            if new_points.size() == 2:
                corners.insert(i, new_points[1])
                i += 1

            size = corners.size()

    if corners.size() == 0:
        return []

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

    _draw_debug_outline(corners, camera, Color.GREEN)
    _draw_debug_outline([bottom_left, top_left, top_right, bottom_right], camera)

    return [
        frustum[0],  # Near
        frustum[1],  # Far
        Plane(top_left, camera.global_position, bottom_left),  # Left
        Plane(top_right, camera.global_position, top_left),  # Top
        Plane(bottom_right, camera.global_position, top_right),  # Right
        Plane(bottom_left, camera.global_position, bottom_right)  # Bottom
    ]


static func _draw_debug_outline(corners: Array[Vector3], camera: Camera3D, color := Color.RED) -> void:
    var screen_space_corners := corners.map(
        func(c: Vector3) -> Vector2: return camera.unproject_position(c)
    )
    for i in range(screen_space_corners.size()):
        Player.get_debug_control().queue_line(
            screen_space_corners[i], screen_space_corners[wrap(i + 1, 0, screen_space_corners.size())], color, 1.5
        )
