# Bugs and suspicious code

Code that is likely wrong or that behaves differently from how it reads.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`asm_style`](#asm_style) | Confusing code in inline asm statements | on |
| [`auto_function`](#auto_function) | Auto function without return statement | off |
| [`auto_ref_assignment`](#auto_ref_assignment) | Assignment to auto-ref function parameters | on |
| [`backwards_range`](#backwards_range) | Ranges and slices whose start is larger than their end | on |
| [`body_on_disabled_func`](#body_on_disabled_func) | Function bodies on disabled functions | on |
| [`builtin_property_names`](#builtin_property_names) | Methods or properties whose names conflict with built-in properties | on |
| [`catch_control_flow`](#catch_control_flow) | Catch clauses that swallow exceptions or only branch on them | off |
| [`constructor`](#constructor) | Constructors that are ambiguous or can never use their default arguments | on |
| [`delete`](#delete) | Use of the deprecated 'delete' keyword | on |
| [`exception`](#exception) | Catch clauses that catch Error or Throwable | on |
| [`http_timeout`](#http_timeout) | HTTP requests (std.net.curl, vibe.d) without a timeout | off |
| [`if_else_same`](#if_else_same) | If statements whose 'then' block is the same as the 'else' block | on |
| [`incorrect_infinite_range`](#incorrect_infinite_range) | Incorrect infinite range definitions | on |
| [`label_var_same_name`](#label_var_same_name) | Labels with the same name as variables | on |
| [`lambda_return`](#lambda_return) | Unclear lambda syntax | on |
| [`length_subtraction`](#length_subtraction) | Subtraction from .length properties | on |
| [`logical_precedence`](#logical_precedence) | Confusing logical operator precedence | on |
| [`mismatched_args`](#mismatched_args) | Mismatched argument and parameter names | on |
| [`object_const`](#object_const) | Non-const opEquals, opCmp, toHash and toString methods | on |
| [`opequals_tohash`](#opequals_tohash) | Types that define only one of opEquals and toHash | on |
| [`static_if_else`](#static_if_else) | Else if that should be else static if | on |
| [`trust_too_much`](#trust_too_much) | @trusted applied to a bigger scope than a single function | on |
| [`unused_result`](#unused_result) | Unused function return values | on |
| [`useless_assert`](#useless_assert) | Asserts that are always true | on |
| [`vcall_in_ctor`](#vcall_in_ctor) | Virtual calls in the class constructors | on |

## `asm_style`

Checks for confusing code in inline asm statements. On by default.

Reported:

```d
int loadSecond()
{
	int[2] samples = [4, 8];
	int result;
	asm
	{
		mov EAX, samples[4];
		// warning: This is confusing because it looks like an array index. Rewrite a[1] as [a + 1] to clarify.
		mov result, EAX;
	}
	return result;
}
```

Accepted:

```d
int loadSecond()
{
	int[2] samples = [4, 8];
	int result;
	asm
	{
		mov EAX, [samples + 4];
		mov result, EAX;
	}
	return result;
}
```

## `auto_function`

Check for auto function without return statement. Off by default.

Reported:

```d
auto clear(ref int count)
// warning: Auto function without return statement, prefer replacing auto with void
{
	count = 0;
}
```

Accepted:

```d
void clear(ref int count)
{
	count = 0;
}
```

## `auto_ref_assignment`

Checks for assignment to auto-ref function parameters. On by default.

Reported:

```d
void reset(T)(auto ref T count)
{
	count = 0;
	// warning: Assignment to auto-ref function parameter.
}
```

Accepted:

```d
void reset(T)(ref T count)
{
	count = 0;
}
```

## `backwards_range`

Check for ranges and slices whose start is larger than their end. On by default.

Reported:

```d
int[] middle(int[] scores)
{
	return scores[3 .. 1];
	// warning: 3 is larger than 1. This slice is likely incorrect.
}
```

Accepted:

```d
int[] middle(int[] scores)
{
	return scores[1 .. 3];
}
```

## `body_on_disabled_func`

Check for function bodies on disabled functions. On by default.

Reported:

```d
struct Session
{
	@disable this() {}
	// warning: Constructor marked with '@disabled' should not have a body
}
```

Accepted:

```d
struct Session
{
	@disable this();
}
```

## `builtin_property_names`

Checks for methods or properties whose names conflict with built-in properties. On by default.

Reported:

```d
struct Counter
{
	int init;
	// warning: Avoid naming members 'init'. This can confuse code that depends on the '.init' property of a type.
}
```

Accepted:

```d
struct Counter
{
	int initialCount;
}
```

## `catch_control_flow`

Check for catch clauses that swallow exceptions or only branch on them. Off by default.

Reported:

```d
void sync(void delegate() flush)
{
	try { flush(); }
	catch (Exception error) {}
	// warning: Catch swallows the exception.
}
```

Accepted:

```d
void sync(void delegate() flush)
{
	flush();
}
```

## `constructor`

Check for constructors that are ambiguous or can never use their default arguments. On by default.

Reported:

```d
class Counter
// warning: This class has a zero-argument constructor as well as a constructor with default arguments. This can be confusing.
{
	int count;

	this() {}
	this(int count = 0) { this.count = count; }
}
```

Accepted:

```d
class Counter
{
	int count;

	this() {}
	this(int count) { this.count = count; }
}
```

## `delete`

Check for use of the deprecated 'delete' keyword. On by default.

Reported:

```d
class Buffer {}

void release()
{
	auto buffer = new Buffer;
	delete buffer;
	// warning: Avoid using the 'delete' keyword.
}
```

Accepted:

```d
class Buffer {}

void release()
{
	scope buffer = new Buffer;
}
```

## `exception`

Check for catch clauses that catch Error or Throwable. On by default.

Reported:

```d
void report(void delegate() save)
{
	try { save(); }
	catch (Throwable failure) { throw failure; }
	// warning: Catching Error or Throwable is almost always a bad idea.
}
```

Accepted:

```d
void report(void delegate() save)
{
	try { save(); }
	catch (Exception failure) { throw failure; }
}
```

## `http_timeout`

Check for HTTP requests (std.net.curl, vibe.d) without a timeout. Off by default.

Reported:

```d
import std.net.curl : get;

string fetch(string url)
{
	return get(url).idup;
	// warning: HTTP request `get` has no timeout; pass a connection or settings object with one.
}
```

Accepted:

```d
import std.net.curl : get;

string fetch(string url)
{
	import core.time : seconds;
	import std.net.curl : HTTP;

	auto client = HTTP();
	client.operationTimeout = 2.seconds;
	return get(url, client).idup;
}
```

## `if_else_same`

Checks for if statements whose 'then' block is the same as the 'else' block. On by default.

Reported:

```d
int fee(bool express)
{
	int price;
	if (express) price = 5;
	else price = 5;
	// warning: 'Else' branch is identical to 'Then' branch.
	return price;
}
```

Accepted:

```d
int fee(bool express)
{
	return 5;
}
```

## `incorrect_infinite_range`

Checks for incorrect infinite range definitions. On by default.

Reported:

```d
struct Ones
{
	bool empty() { return false; }
	// warning: Use `enum bool empty = false;` to define an infinite range.
	int front() { return 1; }
	void popFront() {}
}
```

Accepted:

```d
struct Ones
{
	enum empty = false;
	int front() { return 1; }
	void popFront() {}
}
```

## `label_var_same_name`

Checks for labels with the same name as variables. On by default.

Reported:

```d
void drain(int[] batches)
{
	batchesLoop: foreach (count; batches)
	{
		int batchesLoop = count;
		// warning: Variable "batchesLoop" has the same name as a label defined on line 3.
		if (!batchesLoop) break batchesLoop;
	}
}
```

Accepted:

```d
void drain(int[] batches)
{
	batchesLoop: foreach (count; batches)
	{
		int remaining = count;
		if (!remaining) break batchesLoop;
	}
}
```

## `lambda_return`

Check for unclear lambda syntax. On by default.

Reported:

```d
auto doubled(int[] scores)
{
	import std.algorithm : map;
	return scores.map!(score => { return score * 2; });
	// warning: This lambda returns a lambda. Add parenthesis to clarify.
}
```

Accepted:

```d
auto doubled(int[] scores)
{
	import std.algorithm : map;
	return scores.map!(score => score * 2);
}
```

## `length_subtraction`

Checks for subtraction from .length properties. On by default.

Reported:

```d
bool hasNext(size_t index, int[] scores)
{
	return index < scores.length - 1;
	// warning: Avoid subtracting from '.length' as it may be unsigned.
}
```

Accepted:

```d
bool hasNext(size_t index, int[] scores)
{
	return index < scores.length && index + 1 < scores.length;
}
```

## `logical_precedence`

Checks for confusing logical operator precedence. On by default.

Reported:

```d
bool mayRead(bool member, bool active, bool admin)
{
	return member && active || admin;
	// warning: Use parenthesis to clarify this expression.
}
```

Accepted:

```d
bool mayRead(bool member, bool active, bool admin)
{
	return (member && active) || admin;
}
```

## `mismatched_args`

Checks for mismatched argument and parameter names. On by default.

Reported:

```d
int difference(int upper, int lower) { return upper - lower; }

int span(int lower, int upper)
{
	return difference(lower, upper);
	// warning: Argument 2 is named 'upper', but this is the name of parameter 1
}
```

Accepted:

```d
int difference(int upper, int lower) { return upper - lower; }

int span(int lower, int upper)
{
	return difference(upper, lower);
}
```

## `object_const`

Check for non-const opEquals, opCmp, toHash and toString methods. On by default.

Reported:

```d
struct Ticket
{
	string toString() { return "ticket"; }
	// warning: Methods 'opCmp', 'toHash', 'opEquals', 'opCast', and/or 'toString' are non-const.
}
```

Accepted:

```d
struct Ticket
{
	string toString() const { return "ticket"; }
}
```

## `opequals_tohash`

Check for types that define only one of opEquals and toHash. On by default.

Reported:

```d
struct Ticket
// warning: 'Ticket' has method 'opEquals', but not 'toHash'.
{
	uint id;

	bool opEquals(Ticket other) const { return id == other.id; }
}
```

Accepted:

```d
struct Ticket
{
	uint id;

	bool opEquals(Ticket other) const { return id == other.id; }

	size_t toHash() const nothrow @safe { return id; }
}
```

## `static_if_else`

Checks for else if that should be else static if. On by default.

Reported:

```d
size_t width(T)()
{
	static if (is(T == byte)) return 1;
	else if (is(T == short)) return 2;
	// warning: Mismatched static if. Use 'else static if' here.
	else return T.sizeof;
}
```

Accepted:

```d
size_t width(T)()
{
	static if (is(T == byte)) return 1;
	else static if (is(T == short)) return 2;
	else return T.sizeof;
}
```

## `trust_too_much`

Check for @trusted applied to a bigger scope than a single function. On by default.

Reported:

```d
@trusted:
// warning: Trusting a whole scope is a bad idea, `@trusted` should only be attached to the functions individually
uint floatBits(float value)
{
	return *cast(uint*) &value;
}
```

Accepted:

```d
uint floatBits(float value) @trusted
{
	return *cast(uint*) &value;
}
```

## `unused_result`

Check for unused function return values. On by default.

Reported:

```d
int nextScore(int score) { return score + 1; }

void advance(ref int score)
{
	nextScore(score);
	// warning: Function return value is discarded
}
```

Accepted:

```d
int nextScore(int score) { return score + 1; }

void advance(ref int score)
{
	score = nextScore(score);
}
```

## `useless_assert`

Checks for asserts that are always true. On by default.

Reported:

```d
unittest
{
	const scores = [2, 4];
	assert(true);
	// warning: Assert condition is always true.
}
```

Accepted:

```d
unittest
{
	const scores = [2, 4];
	assert(scores.length == 2);
}
```

## `vcall_in_ctor`

Check for virtual calls in the class constructors. On by default.

Reported:

```d
class Queue
{
	this() { reset(); }
	// warning: a virtual call inside a constructor may lead to unexpected results in the derived classes

	void reset() {}
}
```

Accepted:

```d
class Queue
{
	this() { reset(); }

	final void reset() {}
}
```
