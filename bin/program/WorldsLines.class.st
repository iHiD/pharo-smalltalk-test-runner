"
The build adds calls to my class-side methods to main.st (see WorldsLinesPlugin), and I send them to the engine as @line_started and @variable_changed.
After 10,000 lines I send @lines_stopped, and the program carries on with no more events from me.
"
Class {
	#name : #WorldsLines,
	#superclass : #Object,
	#classVars : [
		'Count',
		'Shown',
		'Stopped'
	],
	#category : #Worlds
}

{ #category : #tracing }
WorldsLines class >> line: line [

	Stopped == true ifTrue: [ ^ self ].
	Count := (Count ifNil: [ 0 ]) + 1.
	Count > self limit ifTrue: [
		Stopped := true.
		^ WorldsEvents send: { '@lines_stopped'. line } ].
	WorldsEvents send: { '@line_started'. line }
]

{ #category : #private }
WorldsLines class >> limit [

	^ 10000
]

{ #category : #private }
WorldsLines class >> report: variable value: value line: line [

	| shown |
	shown := self show: value.
	(Shown ifNil: [ Shown := Dictionary new ]) at: variable put: shown.
	WorldsEvents send: { '@variable_changed'. line. variable. shown }
]

{ #category : #tracing }
WorldsLines class >> set: variable to: value line: line [
	"Sent in place of an assignment's value, and for each argument of a block as the block starts."

	Stopped == true ifFalse: [ self report: variable value: value line: line ].
	^ value
]

{ #category : #private }
WorldsLines class >> show: value [

	^ [ value printStringLimitedTo: 200 ]
		  on: Error
		  do: [ :error | error return: '<cannot be shown>' ]
]

{ #category : #tracing }
WorldsLines class >> touched: variable value: value line: line after: result [
	"Sent in place of a statement that sends a message to a variable, such as list add: 3.
	If the variable now shows differently, the message changed it."

	Stopped == true ifFalse: [
		(Shown ifNil: [ Shown := Dictionary new ]) at: variable ifPresent: [ :old | old = (self show: value) ifTrue: [ ^ result ] ].
		self report: variable value: value line: line ].
	^ result
]
