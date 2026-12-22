## Trees of any depth, freed without recursion. Not a port: JavaScript's collector does this for
## Pele.
##
## Pele's parsers keep their nesting on a list of their own, so a diagram nested 20,000 deep
## parses, and so do the ports of them. But Nim frees a tree of `ref`s by calling itself for each
## child, and that call for each level is what used up the stack of a thread (a crash, not an
## error). A type whose trees follow the nesting of the source therefore says how to free itself:
##
## ```nim
## type
##   PartObj = object
##     kids: seq[Part]
##   Part = ref PartObj
##
## when defined(gcDestructors):
##   proc `=destroy`(x: var PartObj) {.raises: [].} =
##     destroyDeep(x, node, todo): giveAll(todo, node.kids)
## ```
##
## Only the memory managers with destructors (ORC, the default, and ARC) need it.
import std/[json, tables]

when defined(gcDestructors):
  proc giveAll*[T](todo: var seq[ref T], kids: var seq[ref T]) {.raises: [].} =
    ## Moves every child into the list of nodes to free.
    for kid in kids.mitems:
      if kid != nil: todo.add move(kid)

  proc giveAll*[K, T](todo: var seq[ref T], kids: var OrderedTable[K, ref T]) {.raises: [].} =
    for kid in kids.mvalues:
      if kid != nil: todo.add move(kid)

  proc give*[T](todo: var seq[ref T], kid: var ref T) {.raises: [].} =
    if kid != nil: todo.add move(kid)

  template destroyDeep*[T](x: var T, node, todo, giveChildren: untyped) =
    ## The body of a `=destroy`: `giveChildren` moves the children of `node` into `todo`. A child
    ## that something else still holds keeps its own.
    bind isUniqueRef
    {.cast(raises: []).}:
      var todo: seq[ref T]
      block:
        template node: untyped {.inject, used.} = x
        giveChildren
      while todo.len > 0:
        let kid = todo.pop()
        if isUniqueRef(kid):
          template node: untyped {.inject, used.} = kid[]
          giveChildren
      for field in fields(x):   # not `x.fields`, which a type can declare
        when field isnot SomeOrdinal: `=destroy`(field)

proc release*(j: JsonNode) =
  ## Empties a JSON value that nothing else needs, so that its depth does not matter when it is
  ## freed. (`std/json` declares the type, so it cannot have a `=destroy` here.)
  when defined(gcDestructors):
    var todo = @[j]
    while todo.len > 0:
      let node = todo.pop()
      if node == nil: continue
      case node.kind
      of JArray:
        for it in node.elems: todo.add it
        node.elems.setLen 0
      of JObject:
        for it in node.fields.values: todo.add it
        node.fields.clear()
      else: discard
