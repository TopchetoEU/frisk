# Chunks and chunkifier

A chunk is a list of nodes of a CFG. Each node has a jump index, which determines where it goes to in the "default" case. This index will get filled in as the chunkifier generates the chunk from the AST.

## SSA

Variables in the chunk are of SSA form. This means that once a variable is assigned, it may never be assigned again. Arguments are special variables which are already assigned, hence readonly. The language permits assignment to *some* variable types. The chunkifier creates synthetic variables in such cases.

## Sources

Each node type may contain any amount of sources. Each source produces a value, but most importantly is "pure" - a source never modifies the "environment". All the sources are:

- Variable (negative indices denote arguments)
- Declaration (the name of a declaration in the current namespace)
- Integer literal
- Character literal
- String literal
- Tuple literal (contains a list of sources for each member)

## Destinations

A destination is where a value may be stored. All destinations are:

- Variable (arguments not allowed)
- Declaration (same as the source, must exist in beforehand)
- Void (discards the source)

## Jump index

In order for the node building to be easier, jump indices are utilized. The chunkifier will progressively fill in these indices, until no index is left empty.

Each node, depending on its type, will decide wether or not it will jump to the node at the given index or continue at another point.

## Types of nodes

If not explicitly specified, the node type always jumps at the node's jump index

- Call - contains a function source and an argument list, in the form of a tuple literal, and an optional destination variable. It will call said function with the given arguments and store the return value in the destination variable, if provided
- Move - has a source and destination. Copies the source to the destination. This makes no considerations for `nocopy` semantics, this must be done at a higher level
- Phi - Has a map of node index to variable, as well as a destination variable. Depending on the previous node picks its corresponding variable and assigns it to the destination. If phi contains either a node index which doesn't correspond to another jump index or a jump index to the phi node that isn't described in the phi map exists, the phi node is invalid (in essence, the map must be a bijection between jump indices to the phi node and variable sources)
- Return - Has a source for the return value + an optional source for each `ref` argument. This node ends the execution of the chunk, so its jump index holds no meaning
- Cond - Has a single source. If the source evaluates to true, instead of jumping to the jump index, execution continues with the next node.
- Noop - Does nothing, after which jumps to the jump index. Usually, this is used in place of empty bodies
