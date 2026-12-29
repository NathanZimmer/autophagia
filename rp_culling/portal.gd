@tool
class_name Portal extends Node3D
## TODO

## Number of layers deep the `show_room` call propogates down each `Portal`'s `visible_rooms` and
## how deep duplications run for portals with `remote_connection == true`
const ROOM_VISIBILTY_DEPTH_LIMIT = 10

## TODO
signal room_entered
## TODO
signal room_exited

## Room this portal connects to
@export var _connected_room: Room
## Passing through the portal in this direction will trigger room entry, passing in the opposite
## direction will trigger room exit
@export var _entry_direction := ThresholdTrigger.Direction.NEGATIVE_Z
## TODO
@export var _size: Vector3

@export_group("Trigger")
@export var _groups: Array[StringName]:
    get():
        return _groups

    set(value):
        if _groups == value:
            return
        _groups = value
        if _trigger:
            _trigger.groups = _groups

@export_flags_3d_physics var _collision_layer := 1:
    get():
        return _collision_layer

    set(value):
        if _collision_layer == value:
            return
        _collision_layer = value
        if _trigger:
            _trigger.collision_mask = _collision_layer

@export_flags_3d_physics var _collision_mask := 1:
    get():
        return _collision_mask

    set(value):
        if _collision_mask == value:
            return
        _collision_mask = value
        if _trigger:
            _trigger.collision_mask = _collision_mask

var _trigger: ThresholdTrigger
## AABB in global space
# var _aabb: AABB
var _corners: Array[Vector3]


func _ready() -> void:
    if Engine.is_editor_hint():
        return
    # _aabb = AABB(global_position - (_size * 0.5), _size)
    var half_size :=  Vector3(_size.x / 2, _size.y / 2, 0)
    _corners = [
        to_global(half_size * Vector3(1, -1, 0)),
        to_global(half_size),
        to_global(half_size * Vector3(-1, 1, 0)),
        to_global(half_size * Vector3(-1, -1, 0)),
    ]
    _trigger = _create_threshold_trigger(_size)
    add_child(_trigger)
    _trigger.global_position = global_position
    _trigger.triggered.connect(_on_trigger)


func _on_trigger(_body: Node3D, direction: ThresholdTrigger.Direction) -> void:
    if direction == _entry_direction:
        room_entered.emit()
    else:
        room_exited.emit()


static func _create_threshold_trigger(size: Vector3) -> ThresholdTrigger:
    var shape := BoxShape3D.new()
    shape.size = size
    var collision_shape := CollisionShape3D.new()
    collision_shape.shape = shape
    var trigger := ThresholdTrigger.new()
    trigger.add_child(collision_shape)

    return trigger


## TODO
func get_connected_room() -> Room:
    return _connected_room


## Get portal global corners (with negative z forward) in the order: bottom left (0),
## top left (1), top right (2), bottom right (3)
func get_corners() -> Array[Vector3]:
    return _corners
