# Naming

Names of modules, types, functions and variables.

This file is generated with `dlint --configReference README.md`. Every example in it is run by the unit tests. [All checks](../../README.md#checks) · [Settings that every check has](../../README.md#configuration)

| Check | Looks for | Default |
|---|---|---|
| [`module_name_matches_file`](#module_name_matches_file) | Module declarations that do not match the file path | off |
| [`negative_names`](#negative_names) | Negatively phrased names such as isNotReady | off |
| [`style`](#style) | Names that do not follow the Phobos style guide | on |
| [`vague_names`](#vague_names) | Vague names such as data, temp or obj | off |

## `module_name_matches_file`

Check for module declarations that do not match the file path. Off by default.

Reported:

```d
module totals;
// warning: Module `totals` does not match the file path `module_name_matches_file_example.d`.
```

Accepted:

```d
module module_name_matches_file_example;
```

## `negative_names`

Check for negatively phrased names such as isNotReady. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `allowed` | list | `[]` | Names the negative_names check accepts. |

Reported:

```d
bool isNotReady;
// warning: Name `isNotReady` is negative; use the positive form and negate at the call site.
```

Accepted:

```d
bool isReady;
```

## `style`

Check for names that do not follow the Phobos style guide. On by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `module_name_regex` | string | `'^[\p{Ll}_\d]+$'` | Regular expression that every module and package name must match for style. |

Reported:

```d
int NonMatchingName;
// warning: Variable name 'NonMatchingName' does not match style guidelines.
```

Accepted:

```d
int matchingName;
```

## `vague_names`

Check for vague names such as data, temp or obj. Off by default.

| Setting | Type | Default | Description |
|---|---|---|---|
| `names` | list | `[data, temp, tmp, obj, x, foo, bar, stuff, thing, info]` | Names vague_names reports. |
| `type_suffixes` | list | `[Manager, Helper, Util, Utils, Processor, Handler]` | Type-name suffixes vague_names reports, such as Manager or Helper. |

Reported:

```d
int[] data;
// warning: Name `data` is vague; use a name that says what it holds.
```

Accepted:

```d
int[] scores;
```
