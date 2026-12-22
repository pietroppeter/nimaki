## Drawing from any thread, one drawing at a time. Not a port: JavaScript has one thread.
##
## Like Pele, nimaki keeps some things in globals: the tables of diagram types, the regular
## expressions it has compiled, the palette of the drawing being made. Two threads must not use
## them at once, so each public call (`render`, `parse`...) runs inside `inTurn`, which holds one
## lock (decision 0026). What `inTurn` promises is what the compiler cannot see for itself, so it
## tells it, with `cast(gcsafe)`; without that, a call from a thread or from an async handler does
## not compile.
##
## The lock is not enough on its own, because of two things Nim keeps for each thread:
##
## - **The cycle collector's list** (ORC): the objects of a thread that may be part of a cycle, to
##   look at later. A global of nimaki on that list would be looked at while another thread
##   draws. So a thread empties its list before it lets go of the lock.
## - **The heap.** Memory goes back to the thread it came from. If that thread has ended, giving it
##   back writes where nothing is any more. So when a thread that has drawn ends, it first empties
##   the caches of nimaki, which may hold its memory (they fill again in less than a
##   millisecond). `-d:useMalloc` has one heap for all threads and does not need it; a library
##   called from threads that Nim did not start does need `-d:useMalloc` (as tools/cabi.nim does),
##   since Nim is not told when those end.
##
## With `--threads:off`, in JavaScript, and with the older `--mm:refc` (where threads cannot share
## objects at all), `inTurn` is only its body.

const shared* = compileOption("threads") and defined(gcDestructors) and not defined(js)

when shared:
  import std/rlocks

  var drawing: RLock      ## Reentrant: an icon resolver may itself draw.
  initRLock drawing
  var level {.threadvar.}: int

  type Cache* = proc () {.nimcall, raises: [].}

  when not defined(useMalloc):
    var caches*: seq[Cache]
    var watched {.threadvar.}: bool

    proc emptyCaches() {.gcsafe, raises: [].} =
      {.cast(gcsafe), cast(raises: []).}:
        withRLock drawing:
          for empty in caches: empty()
          GC_fullCollect()

  proc enter*() =
    acquire drawing
    inc level
    when not defined(useMalloc):
      if not watched:
        watched = true
        onThreadDestruction(proc () {.closure, gcsafe, raises: [].} = emptyCaches())

  proc leave*() =
    dec level
    if level == 0:
      {.cast(gcsafe), cast(raises: []).}: GC_fullCollect()
    release drawing

template inTurn*(body: untyped) =
  ## `body`, when no other thread is drawing.
  when shared:
    enter()
    try:
      {.cast(gcsafe).}: body
    finally:
      leave()
  else: body

proc starting*(): bool =
  ## Whether no public call has begun: the modules are setting up their globals, in the main thread.
  when shared: level == 0 else: true

template onThreadEnd*(body: untyped) =
  ## `body` empties a cache of the module: see above.
  when shared and not defined(useMalloc):
    caches.add(proc () {.nimcall, raises: [].} =
      {.cast(raises: []).}: body)

when shared:
  # The main thread has set up nimaki's globals when the program starts; its list may hold some of
  # them. `src/nimaki.nim` calls this last.
  proc started*() = {.cast(gcsafe).}: GC_fullCollect()
else:
  proc started*() = discard
