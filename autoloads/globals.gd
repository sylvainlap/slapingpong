extends Node

enum TableSide { NONE = 0, A = 1, B = -1 }
enum Shot { NORMAL, SMASH, DROP }
enum Outcome { IN, OUT, NET }
enum Difficulty { EASY, NORMAL, DIFFICULT }

const FAULT_PROBABILITIES := {
	# OUT, NET
	Shot.NORMAL: [0.03, 0.03],
	Shot.SMASH: [0.1, 0.05],
	Shot.DROP: [0.05, 0.1],
}

const NET_MARGINS := {
	Shot.NORMAL: 0.06,
	Shot.SMASH: 0.02,
	Shot.DROP: 0.10,
}

var local_side: TableSide = TableSide.A


func opponent(side: TableSide) -> TableSide:
	return -side as TableSide
