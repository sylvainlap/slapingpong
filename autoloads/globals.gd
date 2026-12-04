extends Node

enum TableSide { NONE = 0, A = 1, B = -1 }
enum Shot { NORMAL, SMASH, DROP }
enum Outcome { IN, OUT, NET }
enum Difficulty { EASY, NORMAL, DIFFICULT }

var local_side: TableSide = TableSide.A


func opponent(side: TableSide) -> TableSide:
	return -side as TableSide
