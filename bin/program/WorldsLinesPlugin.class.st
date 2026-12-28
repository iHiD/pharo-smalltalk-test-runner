"
The build compiles main.st with me as a parse plugin, so the compiler hands me the parsed program before it binds any names.
I add calls to WorldsLines to the tree, and every node of the student's code keeps its place in main.st.

- Before the first statement of each line, in the program and in every block, WorldsLines line: 7.
- After that call, at the start of a block, one WorldsLines set: 'each' to: each line: 7 for each argument of the block.
- In place of an assignment's value, as in moves := WorldsLines set: 'moves' to: moves + 1 line: 7.
- In place of a statement that sends a message that may change a variable, as in WorldsLines touched: 'list' value: list line: 8 after: (list add: 3).
  The call gives back the statement's value, so a block that ends with the statement gives the same value.
"
Class {
	#name : #WorldsLinesPlugin,
	#superclass : #OCStaticASTCompilerPlugin,
	#category : #Worlds
}

{ #category : #private }
WorldsLinesPlugin class >> priority [

	^ 50
]

{ #category : #private }
WorldsLinesPlugin class >> readOnlySelectors [
	"Messages that only read their receiver, so a statement that sends one of them reports nothing."

	^ #( #printString #displayString #printOn: #displayNl #printNl #size #isEmpty #notEmpty #isNil #notNil #ifEmpty: #ifNotEmpty: #ifEmpty:ifNotEmpty: #includes: #at: #at:ifAbsent: #first #last #value #value: #value:value: #do: #doWithIndex: #withIndexDo: #reverseDo: #collect: #select: #reject: #detect: #detect:ifNone: #inject:into: #ifTrue: #ifFalse: #ifTrue:ifFalse: #ifFalse:ifTrue: #ifNil: #ifNotNil: #ifNil:ifNotNil: #and: #or: #not #asString #copy #yourself #timesRepeat: #to:do: #to:by:do: #whileTrue: #whileFalse: #whileTrue #whileFalse #max: #min: #abs #even #odd #isString #isNumber )
]

{ #category : #private }
WorldsLinesPlugin >> call: selector arguments: arguments [

	^ RBMessageNode
		  receiver: (RBVariableNode named: #WorldsLines)
		  selector: selector
		  arguments: arguments
]

{ #category : #private }
WorldsLinesPlugin >> changedVariableOf: statement [
	"The variable that a statement sends a message to, if the message may change it."

	| receiver selectors |
	statement isMessage ifTrue: [
		receiver := statement receiver.
		selectors := { statement selector } ].
	statement isCascade ifTrue: [
		receiver := statement receiver.
		selectors := statement messages collect: [ :each | each selector ] ].
	receiver ifNil: [ ^ nil ].
	(receiver isVariable and: [ receiver name first isLowercase ]) ifFalse: [ ^ nil ].
	(#( #self #super #thisContext ) includes: receiver name asSymbol) ifTrue: [ ^ nil ].
	(selectors allSatisfy: [ :each | each isBinary or: [ self class readOnlySelectors includes: each ] ]) ifTrue: [ ^ nil ].
	^ receiver name asString
]

{ #category : #private }
WorldsLinesPlugin >> lineOf: node [

	^ WorldsEvents lineOf: node start in: ast source
]

{ #category : #transforming }
WorldsLinesPlugin >> transform [

	(ast allChildren select: [ :node | node isAssignment ]) do: [ :node |
		node value: (self
				 call: #set:to:line:
				 arguments: { 
						 (RBLiteralValueNode value: node variable name asString).
						 node value.
						 (RBLiteralValueNode value: (self lineOf: node)) }) ].
	(ast allChildren select: [ :node | node isSequence ]) do: [ :sequence | self transformSequence: sequence ]
]

{ #category : #private }
WorldsLinesPlugin >> transformSequence: sequence [

	| statements last |
	sequence statements ifEmpty: [ ^ self ].
	statements := OrderedCollection new.
	last := nil.
	sequence statements doWithIndex: [ :statement :index |
		| line name |
		line := self lineOf: statement.
		line = last ifFalse: [ statements add: (self call: #line: arguments: { (RBLiteralValueNode value: line) }) ].
		last := line.
		(index = 1 and: [ sequence parent isBlock ]) ifTrue: [
			sequence parent arguments do: [ :argument |
				statements add: (self call: #set:to:line: arguments: { 
							 (RBLiteralValueNode value: argument name asString).
							 (RBVariableNode named: argument name).
							 (RBLiteralValueNode value: line) }) ] ].
		name := self changedVariableOf: statement.
		statements add: (name
				 ifNil: [ statement ]
				 ifNotNil: [
					 self call: #touched:value:line:after: arguments: { 
							 (RBLiteralValueNode value: name).
							 (RBVariableNode named: name).
							 (RBLiteralValueNode value: line).
							 statement } ]) ].
	sequence statements: statements
]
