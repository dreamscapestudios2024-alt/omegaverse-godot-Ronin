extends RefCounted
## Tree art frames. All frames share one canvas with the ground point at bottom-centre.
## CUT: 1-3 standing (fresh / one chop / two chops), 4-8 falling, 9 logs, 10-11 logs fading, 12 empty patch.
## GROW: 11 regrowth stages from a seed to a young tree.

const CUT = [
	preload("res://assets/trees/cut_01.png"),
	preload("res://assets/trees/cut_02.png"),
	preload("res://assets/trees/cut_03.png"),
	preload("res://assets/trees/cut_04.png"),
	preload("res://assets/trees/cut_05.png"),
	preload("res://assets/trees/cut_06.png"),
	preload("res://assets/trees/cut_07.png"),
	preload("res://assets/trees/cut_08.png"),
	preload("res://assets/trees/cut_09.png"),
	preload("res://assets/trees/cut_10.png"),
	preload("res://assets/trees/cut_11.png"),
	preload("res://assets/trees/cut_12.png")
]

const GROW = [
	preload("res://assets/trees/grow_01.png"),
	preload("res://assets/trees/grow_02.png"),
	preload("res://assets/trees/grow_03.png"),
	preload("res://assets/trees/grow_04.png"),
	preload("res://assets/trees/grow_05.png"),
	preload("res://assets/trees/grow_06.png"),
	preload("res://assets/trees/grow_07.png"),
	preload("res://assets/trees/grow_08.png"),
	preload("res://assets/trees/grow_09.png"),
	preload("res://assets/trees/grow_10.png"),
	preload("res://assets/trees/grow_11.png")
]
