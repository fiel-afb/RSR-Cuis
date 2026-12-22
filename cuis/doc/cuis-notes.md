# Notes on Cuis Smalltalk 7.8 found while porting RSR

Defects and behaviours of Cuis Smalltalk 7.8 (update #7977) found while porting RSR (GemTalk) and, later, Announcements-Core (Pharo) and the Sparkle client (GemTalk). None is in the ported code: each has a minimal reproduction in plain Cuis, a suggested fix, and the workaround the platform package carries.

Platforms observed: Windows x86_64 VM (Cog Spur) and Linux x86_64 VM (Cog Spur, `VMMaker.oscog-eem.3738`), headless. The header of `Network-Kernel.pck.st` reads "Cuis7.7 #7779"; the package version is `provides 'Network-Kernel' 1 12`.

## 1. `Socket>>waitForDisconnectionFor:` answers the opposite of what its comment says (Network-Kernel)

- The method ends with `^self isConnected`. Comment: *"Return true if it is broken by the deadline, false if not."* — it answers true while the socket is STILL connected.
- Effect: `Socket>>closeAndDestroy:` does `(self waitForDisconnectionFor: t) ifFalse: [ self primSocketAbortConnection: socketHandle ]` — it aborts precisely the socket that has already disconnected. On Windows the primitive fails in that state and `closeAndDestroy:` signals `SocketPrimitiveFailed`; every clean close of a TCP connection fails.
- Reproduction (two ends on loopback):
  ```smalltalk
  | l c s |
  l := Socket newTCP. l listenOn: 46310 backlogSize: 2.
  c := Socket newTCP. c connectTo: (NetNameResolver addressFromString: '127.0.0.1') port: 46310 waitForConnectionFor: 5.
  s := l waitForAcceptFor: 5.
  c closeAndDestroy: 1.          "remote end closes first"
  s closeAndDestroy: 1           "SocketPrimitiveFailed in primSocketAbortConnection: (Windows)"
  ```
- Suggested fix: `^self isConnected not` (or invert the test in `closeAndDestroy:`).
- Workaround: `RsrSocket>>close` = `[nativeSocket closeAndDestroy] on: SocketPrimitiveFailed do: [:ex | nativeSocket destroy]`.

## 2. `Socket>>port` / `localPort` answer 0 for a socket that is bound but not yet listening (Network-Kernel)

- `localPort` does `self isWaitingForConnection ifFalse: [ self waitForConnectionFor: Socket standardTimeout ifTimedOut: [ ^0 ] ]` before asking the primitive. After `bindTo:` a socket is `Unconnected`: it waits the whole `standardTimeout` and answers 0 without ever asking `primSocketLocalPort:` — although the OS already has the port.
- Reproduction:
  ```smalltalk
  | s a |
  s := Socket newTCP.
  a := (SocketAddress fromOldByteAddress: (NetNameResolver addressFromString: '127.0.0.1')) port: 46311; yourself.
  s bindTo: a.
  s port                                      "0, after waiting standardTimeout"
  s primSocketLocalPort: s socketHandle       "46311"
  ```
- Suggested fix: in `localPort`, ask the primitive also in the `Unconnected` state when there is a valid `socketHandle`; wait only when the socket is actually connecting.
- Workaround: `RsrSocket>>port` = `^nativeSocket primSocketLocalPort: nativeSocket socketHandle`.

Side note (not a defect): the SocketPlugin creates TCP sockets with `SO_REUSEADDR = 1`. On Windows this lets a second `bind` to the same port succeed; on Linux the option only frees a port in TIME_WAIT. RSR-Cuis sets the option to 0 on the sockets it creates on Windows only (`Smalltalk platformName = 'Win32'`; Linux answers `'unix'`), which restores the expected failure of the second bind there. The exact setting on Windows would be `SO_EXCLUSIVEADDRUSE`, which the plugin does not expose. On Linux, with the option at 0 the port stays in TIME_WAIT when the server closes first, and the next test on the same port cannot `bind` (Debian container: `RsrSocketTestCase` 10/12 and `RsrConnectionSpecificationTestCase` 4/13 with 0; 11/12 and 13/13 with 1). Defect 1 plays no part in this: with `closeAndDestroy:` fixed the result was the same.

## 3. `UnhandledError>>isResumable` answers `^false` unconditionally (Exceptions-Kernel)

- Stamp `ajh 1/Feb/2003` — inherited from Squeak. Pharo answers `^exception isResumable`.
- Effect: `on: UnhandledError do: [:ue | ue resume: x]` raises `IllegalResumeAttempt` even when the wrapped exception is resumable (Warning, ZeroDivide, any `Error` with `isResumable ^true`). Handling an error of user code "from outside" and resuming is not possible.
- Reproduction (process with no handler for Error):
  ```smalltalk
  [ ZeroDivide new signal: 'x' ] on: UnhandledError do: [ :ue | ue resume: 7 ]   "IllegalResumeAttempt; expected 7"
  ```
- Suggested fix: `isResumable ^exception isResumable`.

## 4. `Error>>defaultAction` and `Exception>>noHandler` do not answer the value of the wrapper's `signal` (Exceptions-Kernel)

- `Error>>defaultAction` is `self noHandler`; `Exception>>noHandler` is `UnhandledError signalForException: self` — without `^`. Even with (3) fixed, `ue resume: 7` answers 7 to `signalForException:`, which drops it; the original `signal` answers the exception itself.
- Reproduction (with 3 applied): `[ (ZeroDivide new signal: 'x') + 1 ] on: UnhandledError do: [ :ue | ue resume: 7 ]` → MNU instead of 8.
- Suggested fix: `^self noHandler` and `^UnhandledError signalForException: self` (Squeak has the `^`).
- Workaround: RSR-Cuis does not touch `UnhandledError`; the platform implements `RsrProcessModel class>>resume:with:` by resuming the original exception (`ue exception resume: v`), whose `signalContext` is alive under `defaultAction`.

## 5. `FinalizationRegistry` keeps one executor per object (Kernel)

- It is an `EphemeronIdentityDictionary`: `add:executor:` on the same key replaces the previous one. Pharo keeps several per key (one entry per `add:finalizer:`).
- Reproduction (`add:executor:`, stamp `jmv 13/Dec/2024`, is `self at: anObject put: anObjectFinalizer`):
  ```smalltalk
  | r k |
  r := FinalizationRegistry new.
  k := Object new.
  r add: k executor: #first.       "any object understanding #finalize; Symbols stand in here"
  r add: k executor: #second.
  r size                           "1 — one ephemeron per key"
  r at: k                          "#second — the first executor is gone"
  ```
- Seen in: the port of Pharo's Announcements-Core, where `WeakAnnouncerTest>>testWeakDoubleAnnouncer` needs two finalizers for the same subscriber (two weak subscriptions on two announcers); the second erased the first and the first subscription was never removed.
- Suggested fix: a multi-executor registry, or an `add:executor:` that accumulates instead of replacing.
- Workaround (a possible one; not needed by RSR-Cuis itself): weak subscriptions of the same subscriber chained through the subscription's `next` instance variable, the link of Igor Stasenko's finalization list (2011, «list and next must be first instance variables»); `register`/`finalize`/`unregister` walk the chain. Limit: an object already registered by another client loses that client's executor — the same holds for any second `add:executor:` on Cuis today.

## 6. A missing superclass silently becomes `ProtoObject` (Kernel / fileIn)

- `UndefinedObject>>subclass:instanceVariableNames:classVariableNames:poolDictionaries:category:` turns an undefined superclass (global nil) into a subclass of `ProtoObject`, with a notice only in the Transcript. In a headless `Feature require:` this goes unnoticed.
- Reproduction (file in a `.st` whose first chunk defines a class under a global that does not exist):
  ```smalltalk
  UndefinedGlobalFoo subclass: #BarOnNil
  	instanceVariableNames: '' classVariableNames: '' poolDictionaries: '' category: 'Test'!
  ```
  ```smalltalk
  (Smalltalk at: #BarOnNil) superclass          "ProtoObject"
  Undeclared includesKey: #UndefinedGlobalFoo   "false"
  ```
  The method is `UndefinedObject>>subclass:instanceVariableNames:classVariableNames:poolDictionaries:category:` (stamp `jmv 13/Mar/2012`); its own comment calls the call «an accident», and the only trace is `Transcript show: 'Attempt to create … as a subclass of nil. …'`.
- Seen in: the port of Sparkle, where ten `Announcement subclass: …` loaded as subclasses of `ProtoObject` with `Undeclared` empty — the class `Announcement` did not exist in Cuis and nothing reported it.
- Suggested fix: record the missing superclass in `Undeclared` (or signal an error), as is done for a missing global in a method body.

## Behaviours that differ from Squeak/Pharo

- Headless, the first compilation stops at a window asking for the author unless `Utilities setAuthorName:initials:` was sent.
- `Smalltalk isHeadless` does not recognize Windows' `-headless`, only `-vm-display-null`/`-nodisplay`.
- Cuis's SUnit has no skip.
- `Random` is not a CSPRNG; there is no `HostRandom`/`SecureRandom` in the base image.
- There is no `bindTo:port:` nor `waitForAcceptFor:ifClosed:ifTimedOut:`; `SocketAddressInformation>>listenWithBacklog:` uses a fixed backlog of 5.
- `DateAndTime class>>fromSeconds:` counts from the 1901 epoch with the local offset; there is no `asSeconds` nor `posixSeconds`.
- `UnicodeString>>asUtf8Bytes` answers the internal buffer without a copy; `String fromUtf8Bytes:` drops code points (`CharacterSequence fromUtf8Bytes:` keeps them).
- A Do-it is compiled whole before it runs: `Feature require: 'X'. SomeClassOfX new` in one Do-it compiles `SomeClassOfX` as `nil` (an undeclared global) and fails at run time with `nil doesNotUnderstand:`; headless, that opens a debugger and hangs. Each `Feature require:` and its first use need separate Do-its (or chunks of a fileIn).

## To confirm (not classified as defects)

- **`Smalltalk snapshot: true andQuit: true` on a headless Linux VM does not write the image** — the `.changes` is written, the `.image` does not appear, with no error. On Windows the same happens when `snapshot:` runs inside an `ensure: [Smalltalk quitPrimitive]`; on Linux it happened without the `ensure:`. Workaround: load the packages at each start instead of saving a preloaded image. Not yet isolated (VM? order of quit?).
- **`Feature require:` swallows a compilation error** in a method inside a `.pck.st`: the load ends "ok" with methods missing. Visible only through `Undeclared` and through tests. A summary of failures at the end of the load would help.
- **A handler with `Error` in its set that does `resignalAs:` loops and freezes the VM** — no minimal reproduction yet, not compared with Pharo.
