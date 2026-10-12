# Arguments

Arguments are passed to a function via the same syntax unit, used for object construction - tuples. A tuple defines a list of members, which may be named:

```c++
struct my_struct {
	int a;
	short b;
	long c;
};

let my_struct val = (10, 5, .c = 5);
```

This means that you are allowed to specify the name of the target parameter:

```c++
printf(.fmt = "Hello, %s", "world!");
```

# Parameters

There are three types of parameter passing:

- Const - the parameter is passed as an immutable reference. This requires no copy semantics
- Ref - the parameter is passed as a mutable reference. This also requires no copy semantics, but, of course, you can't pass your own const parameter as a ref argument
- Own - the parameter is copied in the callee's stack. A copy is required. This differs from just assigning a const parameter to a local, since the caller might be able to move the value, thus overriding a `nocopy` field in the value.

A parameter may also be variadic. This lets the function be called with more arguments than the signature specifies, which will be collected by the variadic parameter:

```c++
let printf(string msg, ...string values) void {
	// ...
}

printf("Hello, {}!", "world");
```
