
extends Node2D

# ETM CREATIVE STUDIOS
# RIFLEMAN - TACTICAL MOVEMENT SYSTEM
# Godot 4.x

@onready var icon: Sprite2D = $Icon
@onready var click_area: Area2D = $ClickArea

var ground: TileMapLayer = null
var movement_blockers: TileMapLayer = null

var is_selected: bool = false
var original_color: Color = Color.WHITE


var movement_range: int = 4
var reachable_cells: Array[Vector2i] = []
var came_from: Dictionary = {}

# Animated movement settings.
var is_moving: bool = false
var movement_step_duration: float = 0.20



# --------------------------------------------------
# INITIALIZATION
# --------------------------------------------------

func _ready() -> void:
	print("========== DEBUG ==========")
	print("Rifleman path: ", get_path())
	print("Parent: ", get_parent().get_path())

	var map_node: Node = get_node_or_null("../../Map")

	if map_node == null:
		print("ERROR: ../../Map does not exist!")
	else:
		print("Map found: ", map_node.get_path())

		for child in map_node.get_children():
			print(
				"Map child: ",
				child.name,
				" | Type: ",
				child.get_class()
			)

	print("===========================")

	ground = get_node_or_null(
		"../../Map/Ground"
	) as TileMapLayer

	movement_blockers = get_node_or_null(
		"../../Map/MovementBlockers"
	) as TileMapLayer

	if ground == null:
		push_error("Ground connection failed.")
		return

	if movement_blockers == null:
		push_error("MovementBlockers connection failed.")
		return

	if ground.tile_set == null:
		push_error("Ground has no TileSet.")
		return

	original_color = icon.modulate

	click_area.input_event.connect(
		_on_click_area_input_event
	)

	print("SUCCESS: Rifleman connected!")
# --------------------------------------------------
# RIFLEMAN SELECTION
# --------------------------------------------------

func _on_click_area_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int
) -> void:
	if is_moving:
		return

	if not event is InputEventMouseButton:
		return

	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	if not event.pressed:
		return

	if ground == null or movement_blockers == null:
		return

	var unit_manager = get_parent()

	if is_selected:
		unit_manager.deselect_unit()
	else:
		unit_manager.select_unit(self)


func select_rifleman() -> void:
	is_selected = true

	# Yellow indicates the selected soldier.
	icon.modulate = Color(1.0, 1.0, 0.3)

	calculate_reachable_cells()
	queue_redraw()

	print("Rifleman selected.")


func deselect_rifleman() -> void:
	is_selected = false
	icon.modulate = original_color

	reachable_cells.clear()
	came_from.clear()

	queue_redraw()

	print("Rifleman deselected.")


# --------------------------------------------------
# MOVEMENT RANGE CALCULATION
# --------------------------------------------------

func calculate_reachable_cells() -> void:
	reachable_cells.clear()
	came_from.clear()

	if ground == null:
		return

	var starting_cell: Vector2i = ground.local_to_map(
		ground.to_local(global_position)
	)

	var frontier: Array[Vector2i] = [starting_cell]

	var distance_from_start: Dictionary = {
		starting_cell: 0
	}

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	while not frontier.is_empty():
		var current_cell: Vector2i = frontier.pop_front()

		var current_distance: int = int(
			distance_from_start[current_cell]
		)

		if current_distance >= movement_range:
			continue

		for direction: Vector2i in directions:
			var next_cell: Vector2i = (
				current_cell + direction
			)

			# Do not revisit cells.
			if distance_from_start.has(next_cell):
				continue

			# Respect map boundaries and obstacles.
			if not is_cell_walkable(next_cell):
				continue

			distance_from_start[next_cell] = (
				current_distance + 1
			)

			came_from[next_cell] = current_cell

			frontier.push_back(next_cell)
			reachable_cells.append(next_cell)

	print(
		"Reachable cells: ",
		reachable_cells.size()
	)

	queue_redraw()


# --------------------------------------------------
# WALKABILITY AND OBSTACLES
# --------------------------------------------------

func is_cell_walkable(cell: Vector2i) -> bool:
	if ground == null or movement_blockers == null:
		return false

	# Only painted ground tiles are walkable.
	if ground.get_cell_source_id(cell) == -1:
		return false

	# Convert Ground cell to world coordinates.
	var ground_position: Vector2 = ground.map_to_local(
		cell
	)

	var world_position: Vector2 = ground.to_global(
		ground_position
	)

	# Convert world position to blocker coordinates.
	var blocker_cell: Vector2i = (
		movement_blockers.local_to_map(
			movement_blockers.to_local(world_position)
		)
	)

	# Painted blocker tiles prevent movement.
	if movement_blockers.get_cell_source_id(
		blocker_cell
	) != -1:
		return false

	# Tiles occupied by other units prevent movement.
	var unit_manager = get_parent()

	if unit_manager.is_cell_occupied(cell, ground, self):
		return false

	return true

# --------------------------------------------------
# MOUSE MOVEMENT
# --------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_selected:
		return

	if event is InputEventMouseButton:
		if (
			event.button_index == MOUSE_BUTTON_RIGHT
			and event.pressed
		):
			try_move_to_mouse_cell()



func try_move_to_mouse_cell() -> void:
	if ground == null or is_moving:
		return

	var target_cell: Vector2i = ground.local_to_map(
		ground.get_local_mouse_position()
	)

	if target_cell not in reachable_cells:
		print("That tile cannot be reached.")
		return

	var movement_path: Array[Vector2i] = reconstruct_path(
		target_cell
	)

	if movement_path.is_empty():
		return

	var unit_manager = get_parent()

	# Request permission to execute an action.
	if not unit_manager.begin_action():
		return

	print("Calculated path: ", movement_path)
	print("Movement steps: ", movement_path.size())

	is_moving = true

	unit_manager.deselect_unit()

	await move_along_path(movement_path)

	is_moving = false

	print("Rifleman reached destination: ", target_cell)

	# Restore player control.
	unit_manager.end_action()




# --------------------------------------------------
# PATH RECONSTRUCTION
# --------------------------------------------------

func reconstruct_path(
	target_cell: Vector2i
) -> Array[Vector2i]:

	var path: Array[Vector2i] = []

	var current_cell: Vector2i = target_cell

	while came_from.has(current_cell):
		path.push_front(current_cell)
		current_cell = came_from[current_cell]

	return path



# --------------------------------------------------
# ANIMATED MOVEMENT
# --------------------------------------------------

func move_along_path(
	path: Array[Vector2i]
) -> void:

	for cell: Vector2i in path:

		var target_position: Vector2 = ground.to_global(
			ground.map_to_local(cell)
		)

		var tween: Tween = create_tween()

		tween.tween_property(
			self,
			"global_position",
			target_position,
			movement_step_duration
		)

		await tween.finished

		print("Rifleman entered cell: ", cell)


# --------------------------------------------------
# MOVEMENT HIGHLIGHTS
# --------------------------------------------------

func _draw() -> void:
	if not is_selected:
		return

	if ground == null:
		return

	if ground.tile_set == null:
		return

	var tile_size: Vector2 = Vector2(
		ground.tile_set.tile_size
	)

	var rectangle_size: Vector2 = (
		tile_size - Vector2(2.0, 2.0)
	)

	for cell: Vector2i in reachable_cells:
		var cell_position: Vector2 = ground.map_to_local(
			cell
		)

		var global_cell_position: Vector2 = (
			ground.to_global(cell_position)
		)

		var local_cell_position: Vector2 = (
			to_local(global_cell_position)
		)

		var highlight_rectangle: Rect2 = Rect2(
			local_cell_position - rectangle_size / 2.0,
			rectangle_size
		)

		# Transparent blue fill.
		draw_rect(
			highlight_rectangle,
			Color(0.15, 0.55, 1.0, 0.25),
			true
		)

		# Blue outline.
		draw_rect(
			highlight_rectangle,
			Color(0.2, 0.7, 1.0, 0.9),
			false,
			1.0
		)
