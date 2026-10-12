# On-stack pointer (references)

References are probably the most complex part of the language, but they are made so that a lot more of your code can remain in the safe domain, without having to constantly rely on the GC.

You are of course free to always use managed pointers, and that is architecturally a completely reasonable choice (and future versions of the compiler will optimize your code so that short-lived managed pointers are converted to either locals or reference).

# Lifetimes

First however, before we talk about reference, we need to discuss lifetimes. A lifetime, in short, is for how long an address will be alive (and meaningful). Of course, an address might be valid for a long while after its lifetime has ran out, but the compiler doesn't give you that guarantee.

There are a few core lifetimes:

- Local - begins from the variable declaration, all the way to the exit of its scope
- Parameter (from the callee side) - matches the scope, from which the current function was called
- Argument (from the caller side) - begins before the call and ends after the call, but before the return value is stored
- Return - matches the infinitely small amount of time after the return of the current function, but before the assignment of the return value in the parent function. This is a virtual lifetime to allow returning references and nocopy structs
- Static - alive during the whole runtime of the program (or at least, observably so). Unmanaged pointers, managed pointers and globals have such lifetimes. Managed pointers, although in most cases die much before the end of the program, will essentially live as long as the program does, at least observably. After all, the GC is a mere memory optimization

If we put all of these lifetimes on a graph, it would look like this:

```
Start of the program ---------------------------------+
                                                      |
Beginning of the caller's local scope ------------+   |
                                                  |   |
Beginning of the call ------------------------+   |   |
Callee's scope                                |   |   |
                                              |   |   |
Ending of the call ---------------------------+---|---|-> argument lifetime
The infinitely small gap between the two ---------|---|-> return lifetime
Assignment of the return value in the parent      |   |
                                                  |   |
Ending of the caller's local scope----------------+---|-> local lifetime / parameter lifetime
                                                      |   (from the viewpoint of the callee)
                                                      |
End of the program------------------------------------+-> static lifetime
```
# Semantics of a reference

The reference has one core invariant, that must be kept so that memory safety can be guaranteed:

*The memory a reference points to must live at least as long as the pointer itself*

This means that the compiler must keep this invariant true, using the following rule:

*When passing/assigning a reference, the reference must live at least as long as the target*

This means that you are essentially allowed only to "trim" the lifetime of a reference, but never extend it. This ensure that you won't pass a reference that will be outlived by the time it is used:

```c
int& ref;

{
	int val = 10;
	ref = &val; // error, because `ref` will outlive `val`
}

int a = *ref; // if we had allowed this, we would be reading garbage memory here
```

# Edge cases

## Nested references

Although the language doesn't disallow nested references, they will have exactly the same lifetime of their parent, so you are very limited in what you can do with them. Generally, you shouldn't use nested references.

## References in globals and the heap

If a reference is stored in a global, it must point to either a global or a heap object. Since managed pointers cannot be converted to a reference with a static lifetime, but only one with an argument lifetime.

## Downcasting managed pointers to references

A managed pointer can only be passed to a function as a view. This allows GC-aware code to use GC-less code. However, you are not allowed to assign a managed pointer to a reference with a static lifetime, although that would be allowed. This restriction is in place since, for example, assigning a managed pointer to a global reference would mean that now we either need to 1. trace references too, defeating the purpose of separating GC and noGC code, or 2. when assigning, check if the previous pointer is managed, if so, unpin it and pin the new managed pointer when assigned to a global reference.

As you can see, dealing with all of that creates a lot of complexity and overhead, so I decided against allowing it, for simplicity's sake. Maybe in a future version of the language, it will be allowed.
