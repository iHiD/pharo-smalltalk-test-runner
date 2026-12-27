"
My class-side methods are the functions of the maze.
"
Class {
	#name : #Maze,
	#superclass : #Object,
	#category : #Maze
}

{ #category : #functions }
Maze class >> canMove [

	^ (Interop exec: 'can_move') = 'true'
]

{ #category : #functions }
Maze class >> move [

	Interop exec: 'move'
]

{ #category : #functions }
Maze class >> turnLeft [

	Interop exec: 'turn_left'
]
