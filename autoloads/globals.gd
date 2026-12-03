extends Node

enum TableSide { NONE = 0, A = 1, B = -1 }
enum Controller { LOCAL, AI, REMOTE }
enum Shot { NORMAL, SMASH, DROP }
enum Outcome { IN, OUT, NET }

var controllers: Dictionary[TableSide, Controller] = {
	TableSide.A: Controller.LOCAL, TableSide.B: Controller.AI
}
var local_side: TableSide = TableSide.A


func opponent(side: TableSide) -> TableSide:
	return -side as TableSide
