Class {
	#name : 'RsrInstruments',
	#superclass : 'RsrObject',
	#category : 'RemoteServiceReplication-Cuis',
	#package : 'RemoteServiceReplication-Cuis'
}

{ #category : 'instrumenting' }
RsrInstruments >> instrument: aBlock
label: aString [

	| time result |
	time := Time millisecondsToRun: [result := aBlock value].
	Transcript
		show: RsrDateAndTime now printString, ': ', aString asString, ' took (', time asString, ') ms.';
		cr.
	^result
]

{ #category : 'instrumenting' }
RsrInstruments >> profile: aBlock
label: aString [
	"Cuis has no TimeProfiler; mirror GemStone's RsrScientist (no-op). MessageTally spyOn: is the native profiler if ever needed."

	^aBlock value
]

{ #category : 'instrumenting' }
RsrInstruments >> profile: aBlock
label: aString
if: aCondition [
	"Cuis has no TimeProfiler; mirror GemStone's RsrScientist (no-op). MessageTally spyOn: is the native profiler if ever needed."

	^aBlock value
]
