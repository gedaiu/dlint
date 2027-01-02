# Documentation and comments

Doc comments on public declarations and the comments inside the code.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`closing_brace_comment`](#closing_brace_comment) | Comments after closing braces such as } // end if | off |
| [`commented_code`](#commented_code) | Comments that contain D code | off |
| [`has_public_example`](#has_public_example) | Public declarations without a documented unittest | off |
| [`max_comment_lines`](#max_comment_lines) | Comments longer than the limit set for their kind | off |
| [`properly_documented_public_functions`](#properly_documented_public_functions) | Public functions with missing or wrong Params, Returns or Throws docs | off |
| [`undocumented_declaration`](#undocumented_declaration) | Undocumented public declarations | on |
| [`unittest_follows_function`](#unittest_follows_function) | Documented unittests that test another declaration than the one above them, because the docs show a unittest as the example of the declaration above it | off |

## `closing_brace_comment`

Check for comments after closing braces such as } // end if. Off by default.

Reported:

```d
void clear(ref int count)
{
	count = 0;
} /* clear */
// warning: Comment after a closing brace; shorten the block or extract a function instead.
```

Accepted:

```d
void clear(ref int count)
{
	count = 0;
}
```

## `commented_code`

Check for comments that contain D code. Off by default.

Reported:

```d
void clear(ref int count)
{
	/* writeln(count); */
	// warning: Comment contains code; delete it, version control remembers.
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

## `has_public_example`

Check for public declarations without a documented unittest. Off by default.

Reported:

```d
/// Number of entries in a pair.
int pairSize() { return 2; }
// warning: Public declaration 'pairSize' has no documented example.
```

Accepted:

```d
/// Number of entries in a pair.
int pairSize() { return 2; }

///
unittest { assert(pairSize() == 2); }
```

## `max_comment_lines`

Check for comments longer than the limit set for their kind. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `line` | int | `5` | Maximum number of lines in a // comment run; -1 means unlimited. |
| `block` | int | `5` | Maximum number of lines in a /* */ comment; -1 means unlimited. |
| `nesting` | int | `5` | Maximum number of lines in a /+ +/ comment; -1 means unlimited. |
| `doc_line` | int | `-1` | Maximum number of lines in a /// comment run; -1 means unlimited. |
| `doc_block` | int | `-1` | Maximum number of lines in a /** */ comment; -1 means unlimited. |
| `doc_nesting` | int | `-1` | Maximum number of lines in a /++ +/ comment; -1 means unlimited. |

Reported:

```d
module retry;

/* Requests can time out.
// warning: Comment has 7 lines; the maximum is 5.
 * A timeout may leave the request pending.
 * Keep its identifier for the second attempt.
 * The server can then discard duplicates.
 * Give up after the second attempt.
 */
enum maxAttempts = 2;
```

Accepted:

```d
module retry;

/* Retry once with the same identifier so the server can discard duplicates. */
enum maxAttempts = 2;
```

## `properly_documented_public_functions`

Check for public functions with missing or wrong Params, Returns or Throws docs. Off by default.

Reported:

```d
/// Prints the current total.
void report(int total) { import std.stdio; writeln(total); }
// warning: Parameter total isn't documented in the `Params` section.
```

Accepted:

```d
/// Prints the current total.
/// Params:
///     total = Number of entries processed.
void report(int total) { import std.stdio; writeln(total); }
```

## `undocumented_declaration`

Checks for undocumented public declarations. On by default.

Reported:

```d
int capacity;
// warning: Public declaration 'capacity' is undocumented.
```

Accepted:

```d
/// Maximum number of queued entries.
int capacity;
```

## `unittest_follows_function`

Check for documented unittests that test another declaration than the one above them, because the docs show a unittest as the example of the declaration above it. Off by default.

Reported:

```d
/// Adds two numbers
int add(int first, int second)
{
	return first + second;
}

/// Subtracts two numbers
int subtract(int first, int second)
{
	return first - second;
}

///
unittest
// warning: This documented unittest tests `add` but follows `subtract`, so the docs do not show it as an example of `add`; move it below `add`.
{
	assert(add(1, 2) == 3);
}
```

Accepted:

```d
/// Adds two numbers
int add(int first, int second)
{
	return first + second;
}

///
unittest
{
	assert(add(1, 2) == 3);
}

/// Subtracts two numbers
int subtract(int first, int second)
{
	return first - second;
}
```
