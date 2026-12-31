# Unused and redundant code

Code that can be removed without changing what the program does.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`could_be_immutable`](#could_be_immutable) | Variables that could be declared immutable | on |
| [`final_attribute`](#final_attribute) | Useless usage of the final attribute | on |
| [`redundant_attributes`](#redundant_attributes) | Redundant attributes | on |
| [`redundant_parens`](#redundant_parens) | Redundant parenthesis | on |
| [`redundant_storage_classes`](#redundant_storage_classes) | Redundant storage classes on variable declarations | on |
| [`unused_imports`](#unused_imports) | Selective or renamed imports whose names are never used | off |
| [`unused_label`](#unused_label) | Unused labels | on |
| [`unused_parameter`](#unused_parameter) | Unused function parameters | on |
| [`unused_variable`](#unused_variable) | Unused variables | on |
| [`useless_initializer`](#useless_initializer) | Useless user defined initializers | off |

## `could_be_immutable`

Checks for variables that could be declared immutable. On by default.

Reported:

```d
int nextBatch(int count)
{
	int doubled = count * 2;
	// warning: Variable doubled is never modified and could have been declared const or immutable.
	return doubled + 1;
}
```

Accepted:

```d
int nextBatch(int count)
{
	immutable doubled = count * 2;
	return doubled + 1;
}
```

## `final_attribute`

Check for useless usage of the final attribute. On by default.

Reported:

```d
final int capacity() { return 64; }
// warning: Useless final attribute, global functions are never virtual
```

Accepted:

```d
int capacity() { return 64; }
```

## `redundant_attributes`

Check for redundant attributes. On by default.

Reported:

```d
class Counter
{
private:
	private int count;
	// warning: same visibility attribute used as defined on line 3.
}
```

Accepted:

```d
class Counter
{
private:
	int count;
}
```

## `redundant_parens`

Checks for redundant parenthesis. On by default.

Reported:

```d
void start(bool isReady)
{
	if ((isReady))
	// warning: Redundant parenthesis.
	{
	}
}
```

Accepted:

```d
void start(bool isReady)
{
	if (isReady)
	{
	}
}
```

## `redundant_storage_classes`

Check for redundant storage classes on variable declarations. On by default.

Reported:

```d
immutable shared int requestLimit = 10;
// warning: Variable declaration for `requestLimit` has redundant attributes (`immutable`, `shared`).
```

Accepted:

```d
immutable int requestLimit = 10;
```

## `unused_imports`

Check for selective or renamed imports whose names are never used. Off by default.

Reported:

```d
import std.algorithm : map, filter;
// warning: Imported symbol `map` is never used.

auto positive(int[] scores) { return scores.filter!(score => score > 0); }
```

Accepted:

```d
import std.algorithm : filter;

auto positive(int[] scores) { return scores.filter!(score => score > 0); }
```

## `unused_label`

Checks for unused labels. On by default.

Reported:

```d
void clear(ref int count)
{
retry:
// warning: Label "retry" is not used.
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

## `unused_parameter`

Checks for unused function parameters. On by default.

Reported:

```d
int doubled(int score, int bonus) { return score * 2; }
// warning: Parameter bonus is never used.
```

Accepted:

```d
int doubled(int score) { return score * 2; }
```

## `unused_variable`

Checks for unused variables. On by default.

Reported:

```d
int doubled(int score)
{
	int bonus = 2;
	// warning: Variable bonus is never used.
	return score * 2;
}
```

Accepted:

```d
int doubled(int score)
{
	return score * 2;
}
```

## `useless_initializer`

Check for useless user defined initializers. Off by default.

Reported:

```d
int count = int.init;
// warning: Variable 'count' initializer is useless because it does not differ from the default value
```

Accepted:

```d
int count;
```
