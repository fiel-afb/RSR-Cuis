Extension { #name : 'RsrCharacterArrayReference' }

{ #category : '*RemoteServiceReplication-Cuis' }
RsrCharacterArrayReference >> convertBytes: aByteArray [

	^aByteArray utf8Decoded
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrCharacterArrayReference class >> convertToBytes: aCharacterArray [

	^aCharacterArray asUtf8Bytes

]
