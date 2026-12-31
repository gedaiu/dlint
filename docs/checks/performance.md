# Performance

Hidden allocations and indirection in code that has to be fast.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`append_in_loop`](#append_in_loop) | `~=` inside loops on arrays without an earlier `reserve` call | off |
| [`array_iteration`](#array_iteration) | `foreach` over `.array`, which copies a range only to iterate it | off |
| [`enum_array_literal`](#enum_array_literal) | Array literals that cause unnecessary allocation | on |
| [`missing_nogc`](#missing_nogc) | Functions not marked @nogc, skipping those whose attributes are inferred | off |
| [`non_final_class`](#non_final_class) | Classes that are neither final nor abstract and are not extended in their module | off |
| [`raw_loop`](#raw_loop) | Range algorithms called with a lambda that a plain loop can replace | off |

## `append_in_loop`

Check for `~=` inside loops on arrays without an earlier `reserve` call. Off by default.

Reported:

```d
int[] doubleScores(int[] scores)
{
	int[] doubled;
	foreach (score; scores)
		doubled ~= score * 2;
		// warning: `doubled ~=` inside a loop reallocates as the array grows; call `doubled.reserve` before the loop.
	return doubled;
}
```

Accepted:

```d
int[] doubleScores(int[] scores)
{
	int[] doubled;
	doubled.reserve(scores.length);
	foreach (score; scores)
		doubled ~= score * 2;
	return doubled;
}
```

## `array_iteration`

Check for `foreach` over `.array`, which copies a range only to iterate it. Off by default.

Reported:

```d
import std.array : array;

int total(R)(R scores)
{
	int sum;
	foreach (score; scores.array)
	// warning: `.array` allocates a copy only to iterate it; iterate the range directly.
		sum += score;
	return sum;
}
```

Accepted:

```d
int total(R)(R scores)
{
	int sum;
	foreach (score; scores)
		sum += score;
	return sum;
}
```

## `enum_array_literal`

Check for array literals that cause unnecessary allocation. On by default.

Reported:

```d
enum weights = [2, 3, 5];
// warning: This enum may lead to unnecessary allocation at run-time. Use 'static immutable weights = [ ...' instead.
```

Accepted:

```d
static immutable weights = [2, 3, 5];
```

## `missing_nogc`

Check for functions not marked @nogc, skipping those whose attributes are inferred. Off by default.

Reported:

```d
int twice(int value) { return value * 2; }
// warning: Function `twice` is not `@nogc`; mark it so the compiler rejects hidden allocations.
```

Accepted:

```d
int twice(int value) @nogc { return value * 2; }
```

## `non_final_class`

Check for classes that are neither final nor abstract and are not extended in their module. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `extensible` | list | `[]` | Class names that are meant to be extended, for non_final_class. |

Reported:

```d
class Counter { int count; }
// warning: Class `Counter` is not final, so its methods are virtual and cannot be inlined; mark it `final`, or `abstract` if it is meant to be extended.
```

Accepted:

```d
final class Counter { int count; }
```

## `raw_loop`

Check for range algorithms called with a lambda that a plain loop can replace. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `functions` | list | `[map, filter, each, reduce, fold, any, all, count, countUntil, canFind, find, until, minElement, maxElement, sum]` | Range functions reported by raw_loop. |

Reported:

```d
import std.algorithm : map;
import std.array : array;

int[] doubled(int[] scores)
{
	return scores.map!(score => score * 2).array;
	// warning: `map!` wraps a lambda in a range; write a plain loop instead.
}
```

Accepted:

```d
int[] doubled(int[] scores)
{
	int[] result;
	result.reserve(scores.length);
	foreach (score; scores)
		result ~= score * 2;
	return result;
}
```
