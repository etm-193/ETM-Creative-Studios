
extends Node2D

# ETM CREATIVE STUDIOS
# UNIT MANAGEMENT SYSTEM
# Godot 4.x

var selected_unit: Node2D = null
var is_action_in_progress: bool = false


# --------------------------------------------------
# INITIALIZATION
# --------------------------------------------------

func _ready() -> void:
	print("========== UNIT MANAGER ==========")

	for unit in get_children():
		print("Unit detected: ", unit.name)

	print("Unit Manager initialized.")
	print("==================================")


# --------------------------------------------------
# UNIT SELECTION
# --------------------------------------------------


func select_unit(unit: Node2D) -> void:
	# Prevent selection while an action is underway.
	if is_busy():
		print("SELECTION BLOCKED: Action in progress.")
		return

	if selected_unit != null:
		selected_unit.deselect_rifleman()

	selected_unit = unit
	selected_unit.select_rifleman()

	print("Active unit: ", selected_unit.name)



func deselect_unit() -> void:
	if selected_unit == null:
		return

	selected_unit.deselect_rifleman()
	selected_unit = null

	print("No unit selected.")



# --------------------------------------------------
# UNIT OCCUPANCY
# --------------------------------------------------

func is_cell_occupied(
	cell: Vector2i,
	ground: TileMapLayer,
	requesting_unit: Node2D
) -> bool:

	for unit in get_children():

		# Ignore the soldier requesting movement.
		if unit == requesting_unit:
			continue

		if not unit is Node2D:
			continue

		# Determine the other soldier's current tile.
		var occupied_cell: Vector2i = ground.local_to_map(
			ground.to_local(unit.global_position)
		)

		if occupied_cell == cell:
			return true

	return false



# --------------------------------------------------
# ACTION MANAGEMENT
# --------------------------------------------------

func begin_action() -> bool:
	if is_action_in_progress:
		return false

	is_action_in_progress = true

	print("ACTION LOCK: Engaged.")

	return true


func end_action() -> void:
	is_action_in_progress = false

	print("ACTION LOCK: Released.")


func is_busy() -> bool:
	return is_action_in_progress
