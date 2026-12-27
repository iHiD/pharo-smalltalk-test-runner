"Walks until the way ahead is blocked, then turns left."
| moves |
moves := 0.
Transcript show: 'Starting'; cr.
[ Maze canMove ] whileTrue: [
	Maze move.
	moves := moves + 1 ].

Maze turnLeft.
Transcript show: 'Finished after ' , moves printString , ' moves'; cr.
