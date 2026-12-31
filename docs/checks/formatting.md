# Formatting and layout

Where braces, blank lines, attributes and declarations go.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`alias_syntax`](#alias_syntax) | Uses of the old-style alias syntax | on |
| [`allman_braces`](#allman_braces) | Braces that are not on their own line | off |
| [`always_curly`](#always_curly) | Control statements whose body has no braces | off |
| [`attribute_line`](#attribute_line) | Function attributes on their own line after the parameter list | off |
| [`call_wrap`](#call_wrap) | Calls wrapped inside their arguments instead of before their member chain | off |
| [`callee_below_caller`](#callee_below_caller) | Module-level functions declared above the function that first calls them | off |
| [`declaration_spacing`](#declaration_spacing) | Missing or extra blank lines around declarations with a body, and repeated ones elsewhere | off |
| [`declare_near_use`](#declare_near_use) | Local variables declared far from their first use | off |
| [`function_attribute`](#function_attribute) | Poor placement of function attributes | on |
| [`if_constraints_indent`](#if_constraints_indent) | Template constraints that are not indented like their function | off |
| [`imports_sortedness`](#imports_sortedness) | Imports that are not sorted | off |
| [`local_import`](#local_import) | Local imports that are too broad. Only accurate when checking code used with D versions older than 2.071.0 | off |
| [`long_line`](#long_line) | Lines longer than `max_line_length` characters | on |
| [`number_style`](#number_style) | Long number literals without underscores | on |
| [`statement_spacing`](#statement_spacing) | Control statements without a blank line before or after them | off |

## `alias_syntax`

Check for uses of the old-style alias syntax. On by default.

Reported:

```d
alias ulong TicketId;
// warning: Prefer the new "'alias' identifier '=' type ';'" syntax to the old "'alias' type identifier ';'" syntax.
```

Accepted:

```d
alias TicketId = ulong;
```

## `allman_braces`

Check for braces that are not on their own line. Off by default.

Reported:

```d
void clear(ref int count) {
// warning: Braces should be on their own line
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

## `always_curly`

Check for control statements whose body has no braces. Off by default.

Reported:

```d
void addBonus(ref int score)
{
	if (score > 0) score++;
	// warning: if must be follow by a BlockStatement aka. { }
}
```

Accepted:

```d
void addBonus(ref int score)
{
	if (score > 0)
	{
		score++;
	}
}
```

## `attribute_line`

Check for function attributes on their own line after the parameter list. Off by default.

Reported:

```d
int twice(int value)
pure @safe
// warning: Put the function attributes on the line of its parameter list.
{
	return value * 2;
}
```

Accepted:

```d
int twice(int value) pure @safe
{
	return value * 2;
}
```

## `call_wrap`

Check for calls wrapped inside their arguments instead of before their member chain. Off by default.

Reported:

```d
void roundDown(ref int score, int step) { score = score / step * step; }

void update(ref int score)
{
	score.roundDown(
		10);
		// warning: Break the line before the member chain instead of inside the call arguments.
}
```

Accepted:

```d
void roundDown(ref int score, int step) { score = score / step * step; }

void update(ref int score)
{
	score.roundDown(10);
}
```

## `callee_below_caller`

Check for module-level functions declared above the function that first calls them. Off by default.

Reported:

```d
int twice(int count) { return count * 2; }
// warning: Function `twice` is declared above its first caller `batchSize`; move it below.

int batchSize() { return twice(8); }
```

Accepted:

```d
int batchSize() { return twice(8); }

int twice(int count) { return count * 2; }
```

## `declaration_spacing`

Check for missing or extra blank lines around declarations with a body, and repeated ones elsewhere. Off by default.

Reported:

```d
void startTimer() {}
void stopTimer() {}
// warning: Separate this declaration from the previous one with exactly one blank line.
```

Accepted:

```d
void startTimer() {}

void stopTimer() {}
```

## `declare_near_use`

Check for local variables declared far from their first use. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `max_distance` | int | `5` | Maximum number of lines between a local variable declaration and its first use. |

Reported:

```d
size_t countWords(string first, string second)
{
	size_t total;
	// warning: Variable `total` is declared 8 lines before its first use; the maximum is 5.
	import std.algorithm : splitter;
	import std.range : walkLength;

	const prefix = first.splitter.walkLength;
	const suffix = second.splitter.walkLength;

	total = prefix + suffix;
	return total;
}
```

Accepted:

```d
size_t countWords(string first, string second)
{
	import std.algorithm : splitter;
	import std.range : walkLength;

	const prefix = first.splitter.walkLength;
	const suffix = second.splitter.walkLength;

	const total = prefix + suffix;
	return total;
}
```

## `function_attribute`

Checks for poor placement of function attributes. On by default.

Reported:

```d
struct Counter
{
	int count;

	const int current() { return count; }
	// warning: 'const' is not an attribute of the return type. Place it after the parameter list to clarify.
}
```

Accepted:

```d
struct Counter
{
	int count;

	int current() const { return count; }
}
```

## `if_constraints_indent`

Check for template constraints that are not indented like their function. Off by default.

Reported:

```d
int twice(T)(T value)
	if (is(T == int))
	// warning: If constraints should have the same indentation as the function
{
	return value * 2;
}
```

Accepted:

```d
int twice(T)(T value)
if (is(T == int))
{
	return value * 2;
}
```

## `imports_sortedness`

Check for imports that are not sorted. Off by default.

Reported:

```d
import std.stdio;
import std.algorithm;
// warning: The imports are not sorted in alphabetical order
```

Accepted:

```d
import std.algorithm;
import std.stdio;
```

## `local_import`

Checks for local imports that are too broad. Only accurate when checking code used with D versions older than 2.071.0. Off by default.

Reported:

```d
void report(int count)
{
	import std.stdio;
	// warning: Local imports should specify the symbols being imported to avoid hiding local symbols.
	writeln(count);
}
```

Accepted:

```d
void report(int count)
{
	import std.stdio : writeln;
	writeln(count);
}
```

## `long_line`

Checks for lines longer than `max_line_length` characters. On by default.

Reported:

```d
enum string exportTimeoutMessage = "The quarterly report could not be generated because the export service did not answer within the configured time limit.";
// warning: Line is longer than 120 characters
```

Accepted:

```d
enum string exportTimeoutMessage = "The quarterly report could not be generated because the export service "
	~ "did not answer within the configured time limit.";
```

## `number_style`

Check for long number literals without underscores. On by default.

Reported:

```d
enum maxRequests = 10000;
// warning: Use underscores to improve number constant readability.
```

Accepted:

```d
enum maxRequests = 10_000;
```

## `statement_spacing`

Check for control statements without a blank line before or after them. Off by default.

Reported:

```d
int firstScore(int[] scores)
{
	const count = scores.length;
	if (count == 0)
	// warning: Separate this statement from the previous one with a blank line.
		return 0;

	return scores[0];
}
```

Accepted:

```d
int firstScore(int[] scores)
{
	const count = scores.length;

	if (count == 0)
		return 0;

	return scores[0];
}
```
