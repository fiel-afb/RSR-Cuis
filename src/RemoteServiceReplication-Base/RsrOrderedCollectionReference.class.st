"
No class-specific documentation for RsrOrderedCollectionReference, hierarchy is:
Object
  RsrObject
    RsrReference
      RsrImmediateReference
        RsrValueReference( value)
          RsrOrderedCollectionReference

"
Class {
	#name : 'RsrOrderedCollectionReference',
	#superclass : 'RsrCollectionReference',
	#category : 'RemoteServiceReplication-Base',
	#package : 'RemoteServiceReplication-Base'
}

{ #category : 'encoding/decoding' }
RsrOrderedCollectionReference >> encode: aStream
using: anEncoder [

	anEncoder
		encodeOrderedCollectionReference: self
		onto: aStream
]

{ #category : 'other' }
RsrOrderedCollectionReference >> resolve: aConnection [

	| oc |
	oc := OrderedCollection new.
	intermediate do: [:each | oc add: (each resolve: aConnection)].
	^oc
]
