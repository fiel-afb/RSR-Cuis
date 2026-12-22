Extension { #name : 'RsrCharacterArrayReference' }

{ #category : '*RemoteServiceReplication-Cuis' }
RsrCharacterArrayReference >> convertBytes: aByteArray [

	^(CharacterSequence fromUtf8Bytes: aByteArray)
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrCharacterArrayReference class >> convertToBytes: aCharacterArray [

	^aCharacterArray asUtf8Bytes

]
