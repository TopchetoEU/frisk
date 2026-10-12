# Instances and their uniqueness

Before we continue further, we need to explain instances. An instance is a logical unique value. Two values may be bitwise indistinguishable, but they are two logical unique and different instances.

```c
struct my_struct_t {
	int a;
	int b;
}

my_struct_t a = { a = 10, b = 5 }; // A holds a unique instance
my_struct_t b = a; // Now B holds another instance, albeit equal to a (a == b)
my_struct_t c = { a = 15, b = 20 }; // Now c holds a third instance, which is value-wise different from a and b
```

It is important to point out that the "uniqueness" of instances is only a logical, compile-time construct. In the runtime, the values of a and b are indistinguishable from each other.

# Instance owners and their lifetimes

An instance must always be owned. An ownership is the place where the value is stored in memory. For example, above, those instances were owned by the local variables "a", "b" and "c".

All owners of instances are:
- locals
- globals
- managed heap pointers
- arguments, marked with `move` (not really, but we'll get to that later)
- return statements, while returning

The lifetime of an owner depends on the owner itself:
- locals - as long as their function's frame lifetime
- globals - static lifetime, or during the whole runtime
- managed heap pointers - as long as the pointer is reachable, or for all intents and purposes, a static lifetime, since the end of its lifetime cannot be observed (by design) by the code
- return statements - an infinitely small lifetime exactly after the end of the function call (we will talk about this later)

# Assigning instances to owners

In order for an owner to get its instance, an instance must be constructed and assigned to that owner. There are two ways of assigning - moving and copying. A move is performed whenever the compiler can guarantee that the source's lifetime ends after the assignment. Such are:

- assignment of a local to a return (the return's lifetime begins after the function has ended, and after the local has died)
- assignment of a return value to a local (the return value dies exactly after the assignment, just in time for a move to be possible)

In all other cases, we enter the situation where after the assignment, two of the same instance must live alongside each other. In such cases, intuitively, we need to copy the instance.

# Arguments and views

So far we've talked about owners and assignments. However, now it's time to talk about views of instances.

Most of the times, you want to have a single owner, and have other parts of the code take "views" of that data. This language has been designed with that idea in mind - arguments are NOT owners, and they only take a readonly, immutable view of an instance - this ensures the instance needs not be assigned.

This allows you to pass `nocopy` types as arguments, without worrying about copy semantics.

However, when you want the callee to mutate your object, you can pass an on-stack pointer to it:

```c
struct nocopy my_struct_t {
	int val;
}

void increaser(my_struct_t& self) {
	*self.val++;
}

my_struct_t self = { val = 10 };

increaser(&self);
```

In this case, at no point did we have to copy the only `my_struct_t` instance - we only created it, moved it to `self`, then took a pointer to it, passed it to `increaser` and increased `val` inside it. We are still working with the same underlying instance.

# `own` arguments

Such arguments are "owners" and require the instance, passed to the function to be assigned. This means that passing a value to an `own` parameter is the same as assigning it to a local.

For example, the `new` operator's only parameter - the value to turn into a manged pointer, will be `own`, forcing you to be the data owner, so that you can transfer ownership to the `new` operator, which will make a managed pointer the new owner of the passed instance.

# Copying

When a copy of an instance is required, we need to duplicate the instance somehow. By default, all structures are bitwise-copyable (not marked with `nocopy`). In those cases, just like in C, you can safely copy the instance into the new owner.

However, in this case:

```c
struct my_list_t {
	int* arr;
	size_t n, cap;
}

void add(my_list_t& self, int a) {
	if (self.n >= self.cap) {
		self.cap *= 2;
		self.arr = realloc(self.arr, sizeof *self.arr * self.cap);
	}

	self.arr[self.n++] = a;
}

...

my_list_t a;
add(&a, 10);
add(&a, 5);

my_list_t b = a;
add(&b, 8);
```

In this case, b may invalidate a's pointer, which will lead to memory corruption, thus breaking the memory guarantees. Such structs are marked with `nocopy` by the author:

```c
struct nocopy my_list_t {
	...
};
```

For such structs, we outright ban the copying assign type. Of course, the author is free (and encouraged to) provide an implementation for `copy()`, which makes a safe shallow copy of the object, or `clone()`, which makes a deep copy respectively.
