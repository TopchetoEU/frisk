In the simplest terms, a namespace is a list of named overloads. Each overload contains a list of nested namespaces and declarations. Each declaration is a pair of type and value.

```c
let int a = 10;
let i8 b = 5;
let string c = "test";
```

The resulting namespace from this will have three overloads: `a`, `b` and `c`, each having one declaration in them and no subnamespaces.

## Overloads

This language allows defining the same name in a namespace multiple times, provided the value is of a different type:

```c
// Valid
let int foo = 10;
let string foo = "test";

// Invalid
let int foo = 10;
let int foo = 5;
```

When a name from a namespace is referenced in an expression, the interpreter will resolve that to a concrete type. If that is not possible, the interpreter will give an ambiguity error. The only exception is when a typeless declaration's value is a namespace name:

```c
let int a += 10;
let string a += "test";

// Gets both overloads of `a`
let b = a;
```

When resolving to a concrete type, the interpreter recursively resolves the expression, using a "target" type. Such a target type, for example, is the type of the variable you're assigning to, the return type of the function the return statement is in, etc... There are some cases in which no target type is used - a call statement, for example. In these cases, ambiguities are a greater possibility, and a programmer should resolve them manually.

## Nested namespaces

Nested namespaces are implicitly declared, depending on the declaration's name:

```c
// Here, `a` is declared as a nested namespace in the curent one, `b` of `a`, and `c` as an overload in `b`
let int a.b.c = 10;
```

## Namespace attachment

When a type is referenced, if a nested namespace of the same name exists, it will get "packaged" with the type reference. This facilitates method calls of that type:

```c
struct my_struct {
	int a, b;
}
let my_struct.print(my_struct self) {
	pprint(.a = self.a, .b = self.b);
}

// the `my_struct` namespace gets referenced alongside the `my_struct` type
my_struct val = (10, 5);
val.print();
```

## Namespace mutability

Namespaces are mutable only by the owner. The owner is either the file in which the root namespace was created or the original parent of a nested namespace. All other mutations of a namespace will copy it:

```c
let sub1.a = 10;
let sub1.b = "test";

// Copies the namespace (the interpreter implements this as CoW)
let sub2 = sub1;
```

This means that you can't modify a namespace under the feet of other modules. The only exception is if you import another module that recursively imports you. In that case, the second module will get your namespace, but in an unfinished form.
