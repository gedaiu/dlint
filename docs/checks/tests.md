# Tests

How unit tests are named, written and annotated.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`assert_without_msg`](#assert_without_msg) | Asserts without an explanatory message | off |
| [`explicitly_annotated_unittests`](#explicitly_annotated_unittests) | Unittests without an explicit @safe or @system | off |
| [`max_asserts`](#max_asserts) | Unittest blocks with too many asserts | off |
| [`nondeterministic_tests`](#nondeterministic_tests) | Wall-clock time and unseeded randomness in unittest blocks | off |
| [`test_conditionals`](#test_conditionals) | If, switch and ?: inside unittests and trial it/describe/describeCredentialsRule calls | off |
| [`test_imports_subject`](#test_imports_subject) | Test modules that do not import the module they are named after | off |
| [`test_loops`](#test_loops) | Loops inside unittests and trial it/describe/describeCredentialsRule calls | off |
| [`test_name_should`](#test_name_should) | "should" in unittest doc comments and trial it/describe names | off |
| [`unittest_string_name`](#unittest_string_name) | Unittests named with a string attribute instead of a /// comment | off |

## `assert_without_msg`

Check for asserts without an explanatory message. Off by default.

Reported:

```d
unittest
{
	assert("queue".length == 5);
	// warning: An assert should have an explanatory message
}
```

Accepted:

```d
unittest
{
	assert("queue".length == 5, "queue has five letters");
}
```

## `explicitly_annotated_unittests`

Check for unittests without an explicit @safe or @system. Off by default.

Reported:

```d
unittest
// warning: A unittest should be annotated with at least @safe or @system
{
	assert("queue".length == 5);
}
```

Accepted:

```d
@safe unittest
{
	assert("queue".length == 5);
}
```

## `max_asserts`

Check for unittest blocks with too many asserts. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `max` | int | `10` | Maximum number of asserts in one unittest block. |

Reported:

```d
import std.ascii : isHexDigit;

unittest
// warning: Unittest has 11 asserts; the maximum is 10.
{
	assert(isHexDigit('0'));
	assert(isHexDigit('1'));
	assert(isHexDigit('2'));
	assert(isHexDigit('3'));
	assert(isHexDigit('4'));
	assert(isHexDigit('5'));
	assert(isHexDigit('6'));
	assert(isHexDigit('7'));
	assert(isHexDigit('8'));
	assert(isHexDigit('9'));
	assert(isHexDigit('A'));
}
```

Accepted:

```d
import std.ascii : isHexDigit;
import std.algorithm : all;

unittest
{
	assert("0123456789A".all!isHexDigit);
}
```

## `nondeterministic_tests`

Check for wall-clock time and unseeded randomness in unittest blocks. Off by default.

Reported:

```d
import std.datetime;

unittest
{
	auto timestamp = Clock.currTime();
	// warning: Nondeterministic `currTime` in a unittest; inject a fixed value or a seeded generator.
	assert(timestamp.year >= 2000);
}
```

Accepted:

```d
import std.datetime;

unittest
{
	auto timestamp = DateTime(2024, 1, 1);
	assert(timestamp.year >= 2000);
}
```

## `test_conditionals`

Check for if, switch and ?: inside unittests and trial it/describe/describeCredentialsRule calls. Off by default.

Reported:

```d
unittest
{
	const names = ["Ada"];
	if (names.length) assert(names[0] == "Ada");
	// warning: Conditional inside a test; split it into one test per branch.
}
```

Accepted:

```d
unittest
{
	const names = ["Ada"];
	assert(names == ["Ada"]);
}
```

## `test_imports_subject`

Check for test modules that do not import the module they are named after. Off by default.

The example is the file `tests/shop/cart.d`.

The project also holds `source/shop/cart.d`:

```d
module shop.cart;
```

Reported:

```d
module tests.shop.cart;
// warning: Test module `tests.shop.cart` never imports `shop.cart`.

import std.algorithm : sum;
```

Accepted:

```d
module tests.shop.cart;

import shop.cart;
import std.algorithm : sum;
```

## `test_loops`

Check for loops inside unittests and trial it/describe/describeCredentialsRule calls. Off by default.

Reported:

```d
unittest
{
	const scores = [2, 4];
	foreach (score; scores) assert(score % 2 == 0);
	// warning: Loop inside a test; write one test per case or assert on the whole range.
}
```

Accepted:

```d
unittest
{
	const scores = [2, 4];
	import std.algorithm : all;
	assert(scores.all!(score => score % 2 == 0));
}
```

## `test_name_should`

Check for "should" in unittest doc comments and trial it/describe names. Off by default.

Reported:

```d
/** Adding two scores should return their sum. */
// warning: Test name uses "should"; state the outcome directly, like "returns 5 when given 2 and 3".
unittest { assert(2 + 3 == 5); }
```

Accepted:

```d
/** Adding two scores returns their sum. */
unittest { assert(2 + 3 == 5); }
```

## `unittest_string_name`

Check for unittests named with a string attribute instead of a /// comment. Off by default.

Reported:

```d
@"two scores total five" unittest { assert(2 + 3 == 5); }
// warning: Name this unittest with a `///` comment instead of a string attribute.
```

Accepted:

```d
/// Two scores total five.
unittest { assert(2 + 3 == 5); }
```
