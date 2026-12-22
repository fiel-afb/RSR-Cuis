Extension { #name : 'RsrProcessModel' }

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel >> configureUnhandleExceptionProtection [
	"There is not special configuration necessary to ensure an appropriate UnhandledException hook."

	^nil
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel class >> current [

	^current ifNil: [self resetCurrent]
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel class >> current: concurrency [

	current := concurrency
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel >> currentStackDump [

	| stream context |
	stream := WriteStream on: (String new: 128).
	context := thisContext.
	[context isNil]
		whileFalse:
			[stream
				print: context;
				lf.
			context := context sender].
	^stream contents
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel >> fork: aBlock
at: aPriority
named: aString [

	^[self renameProcess: aString.
	aBlock value] newProcess
		priority: aPriority;
		resume;
		yourself
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel >> fork: aBlock
named: aString [

	^[self renameProcess: aString.
	aBlock value] newProcess
		resume;
		yourself
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel class >> resetCurrent [

	^current := self new
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel class >> resume: anUnhandledException with: aValue [
	"Platform seam: return aValue from the user code's original #signal.
	Cuis: UnhandledError is not resumable (isResumable ^false, ajh 2003) and Error>>defaultAction / Exception>>noHandler
	drop the value, so resume the wrapped exception itself: its signalContext is alive under defaultAction.
	GemStone and Pharo would implement this as ^anUnhandledException resume: aValue (verified in GemStone 3.7.6:
	resuming the wrapped exception there overflows the stack)."

	^anUnhandledException exception resume: aValue
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrProcessModel class >> unhandledExceptionClass [
	"Returns the Pharo UnhandledError class since this will be signaled automatically by the Exception mechanism. We don't need to use RsrUnhandledException."

	^UnhandledError
]
