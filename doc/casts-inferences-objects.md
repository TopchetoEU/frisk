# Type inference

In this language, every expression is evaluated with an additional "target" type being specified. This type tells the compiler to what the expression be assigned, and thus resolves overloads and constructs literals appropriately.

Sometimes, however, there isn't enough context to infer the correct types, in which cases the programmer must explicitly specify the required target types, using the cast syntax - `(type_name)expression`. Unlike other languages, this syntax only explicitly specifies the "target" type of the casted expression.

# Object and array literals

Object literals are defined with a syntax like this: `{ .key1 = val1, .key2 = val2, .(type3) = val3, ... }`, and array literals like this: `{ val1, val2, val3... }`. Trailing commas are optional, but allowed.

Object literals will NOT be wrapped in a `op::lit` call. Instead, an object literal will its 'target' type, and will create an instance of it with the given fields. In the future, when fields can be left unexported, an object literal will refuse to construct a type that has fields, that are not exported to the current file. An object literal will error out if no target type is given or the target type is not a struct/union.

For structs, both object and array literals are allowed. Object literals will initialize every specified field with the given value and the rest with a bitwise zero value (for nocopy types, an init value is required). Arrays will initialize all fields in their struct order, and all leftover fields will be zeroed out. For unions, only object literals with at most one key-val pair are allowed, as array initializers don't make much sence for a construct that may only have a single field at a time.

The special object/array literal of `{}` will initialize any type to bitwise zeroes (provided it is not `nocopy`), as opposed to only structs and fields.

For a nicer syntax, object and array literals may be passed as a single argument to calls without the parens:

```c

void my_func(struct { int a; int b; } arg) {
	print("a: {}, b: {}", a, b);
}

void main() {
	my_func {
		.a = 10,
		.b = 5,
	};
}
```

This enables a nice and efficient named parameter-style syntax, for those who are into that...

# Int, float, char and string Literals

For better ergonomics float, int, char and string literals are converted to object literals of a known shape, and passed to `op::lit`, which bares the responsibility of constructing a useful value out of the literal. This means that, depending on context, a literal of those three types could mean any number of things. For example, one could declare `json op::lit(lit::str lit)`, which parses the literal to a JSON object.

Of course however, the raw data has to be stored *somehow*. This is where a virtual literal-like expression comes in. This expression contains an array of integers (guaranteed to be 8-bit), and has the semantics of an array literal.

Here are the pseudocode that literals resolve to:

```c
int a = 10;
// Resolves to:
int a = op::lit { .int = { 10 } /* A little-endian representation of the integer, may be of any length */ };

string str = "test";
// Resolves to:
string str = op::lit { .str = { 't', 'e', 's', 't' } };

float f = 10.5;
// Resolves to:
float f = op::lit {
	.whole = { 10 } /* The whole part, represented like an int */,
	// Everything after the dot.
	// The logic here is that you take the first 8 bits after the dot, and put them as the first number
	// Then the 2nd 8 bits, 3rd 8 bits and so on.
	.part = { 128 },
};


char c = 't';
// Resolves to:
char c = op::lit { .char = { 't' /* May be multiple bytes, if the char is wider */ } };
```

As you can see, the compiler is made such that it makes no assumptions about size limits - if a user so desires, they may pass a 1000-digit integer, which will be handled fine by the compiler (NOTE: initial lua compiler will support only 64-bit integers and floats). This enables an easy and elegant implementation of bigints and bitnums, where a simple `op::lit` overload takes an int/float literal and returns a bigint/bigfloat conversely.

The standard library defines structs, which these object literals can assign to:

```c
stuct lit::int {
	// TODO: change when i figure out how to do arrays cleanly
	array<u8> int;
}
struct lit::str {
	array<char> str;
}
struct lit::float {
	array<u8> whole, part;
}
```

Here is an example of how a simple `op::lit` would be defined, to handle these:

```c
// Naturally limits an int to 4 bytes, as any more would not be assignable to the argument type
// TODO: figure out how to do fixed and static arrays...
int op::lit(struct { u8[sizeof(int)] int; } lit) {
	int res = 0;
	memcpy(&res, (u8*)lit.int, sizeof(res));
	return res;
}

float op::lit(lit::float lit) {
	float res = 0;

	for (int i = 0; i < lit.part:len(); i++) {
		res += lit.part[i] / (1 << (i + 1) * 8);
	}
	for (int i = 0; i < lit.whole:len(); i++) {
		res += lit.whole[i] * (1 << i * 8);
	}

	return res;
}
```
