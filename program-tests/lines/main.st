"A block in a variable does the job of a function."
| walk list total steps |
walk := [ :n |
	n timesRepeat: [ Maze move ].
	n * 10 ].
list := OrderedCollection new.
list add: 3; add: 4.
total := list inject: 0 into: [ :sum :each | sum + each ].
steps := walk value: 2.
Maze turnLeft. Maze move.
