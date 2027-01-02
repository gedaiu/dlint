# dlint

[![Tests](https://github.com/gedaiu/dlint/actions/workflows/default.yml/badge.svg)](https://github.com/gedaiu/dlint/actions/workflows/default.yml)
[![Latest version](https://img.shields.io/dub/v/dlint.svg)](https://code.dlang.org/packages/dlint)
[![License](https://img.shields.io/dub/l/dlint.svg)](LICENSE_1_0.txt)

dlint is a linter for the [D programming language](https://dlang.org). It finds bugs, unused code, design
problems and style issues, and it can fix some of them for you. It parses code with the frontend of the dmd
compiler, so it understands the same syntax as dmd.

```
$ dlint
./source/app.d(9:6): Warning: Variable unused is never used. (unused_variable_check)
 int unused;
     ^^^^^^
./source/app.d(10:2): Warning: 'Else' branch is identical to 'Then' branch. (if_else_same_check)
 if (doubled > 10)
  return doubled;
 else
  return doubled;
 ^^^^^^^^^^^^^^^^
```

dlint is a fork of [D-Scanner](https://github.com/dlang-community/D-Scanner). It adds more checks, YAML
configuration and an example for every check. Projects that use D-Scanner can switch without changing their
configuration, see [Moving from D-Scanner](#moving-from-d-scanner).

## Install

With [dub](https://dub.pm):

```sh
dub fetch dlint
dub run dlint -- --version
```

Arguments for dlint go after the `--`.

To build from source, use dub or make. Both write the program to `bin/dlint`:

```sh
git clone --recursive https://github.com/gedaiu/dlint.git
cd dlint
dub build
```

Put `bin/dlint` in a folder on your `PATH` to run it as `dlint`.

## Quick start

Create a `dlint.yaml` in the root folder of your project:

```yaml
checks:
  unused_variable:
    enabled: true
  nested_if:
    enabled: true
```

Then run dlint anywhere inside the project:

```sh
dlint               # lint the current folder and its subfolders
dlint lint source/  # lint some files or folders
dlint fix source/   # choose fixes one by one
dlint fix --applySingle source/  # apply every fix that has only one solution
```

dlint exits with status 1 when it finds a problem. It skips hidden folders such as `.dub` and `.git`, and the
`trial_root.d` files that the trial test runner generates.

A run without paths, `dlint` or `dlint lint`, also skips what the `.dlintignore` next to the configuration
lists. Write one file or folder per line, relative to that folder. Lines that start with `#` are comments, and
globs are not supported.

```
# third party code
vendor
source/generated.d
```

In a terminal, dlint ends with a table of warnings per check. Piped output and the other formats leave it out.

## Configuration

dlint uses the `dlint.yaml` of the current folder or of its nearest parent. Use `--config` to point at another
file. `dlint` and `dlint lint` stop with an error when there is no configuration.

```yaml
format:
  indentation: space
  indentation_width: 2
  brace_style: otbs

checks:
  style:
    enabled: true

  long_line:
    enabled: true
    skip_tests: true

  raw_loop:
    enabled: true
    functions: [map, filter, each]
    include: [geo.algo.]
    exclude: [geo.algo.clipper2.]
```

Every check has these settings, and some have more:

| Setting | Meaning |
|---|---|
| `enabled` | Turns the check on or off. |
| `skip_tests` | Leaves out `unittest` blocks. The `--skipTests` option does this for every check. |
| `include` | Runs the check only in modules whose name contains one of these texts. |
| `exclude` | Leaves out modules whose name contains one of these texts. It wins over `include`. |

A check that you leave out keeps its default, which can be on. To see every check with its default, run
`dlint --defaultConfig`. It writes a complete `dlint.yaml` and prints where. In a project that already has a
configuration, the new file goes next to it and **replaces an existing `dlint.yaml`**. Otherwise it goes to
`~/.config/dlint`, and you can copy it into your project.

An unknown check or setting is an error, reported with its line and column.

### Ignoring one declaration

A few checks can be turned off for a single declaration with an attribute that names the key of the check:

```d
@("nolint(dscanner.suspicious.unmodified)")
void example()
{
	int counter = 1;
}
```

This works for `could_be_immutable`, `static_if_else`, `style`, `unused_variable` and `useless_initializer`. The
`--report` option prints the keys.

## Checks

<!-- config-reference:start -->
### The `format` block

| Setting | Type | Default | Description |
|---|---|---|---|
| `max_line_length` | int | `120` | The maximum line length used in `long_line`. |
| `brace_style` | string | `otbs` | Formatting brace style for automatic fixes (allman, otbs, stroustrup, knr) |
| `indentation` | string | `space` | Formatting indentation style for automatic fixes (tab, space) |
| `indentation_width` | int | `2` | Formatting indentation width for automatic fixes (space count, otherwise how wide a tab is) |
| `eol` | string | `lf` | Formatting line ending character (lf, cr, crlf) |

### The `checks` block

Follow the link of a check to see its settings, code that it reports and code that it accepts.

#### [Bugs and suspicious code](docs/checks/bugs.md)

Code that is likely wrong or that behaves differently from how it reads.

| Check | Looks for | Default |
|---|---|---|
| [`asm_style`](docs/checks/bugs.md#asm_style) | Confusing code in inline asm statements | on |
| [`auto_function`](docs/checks/bugs.md#auto_function) | Auto function without return statement | off |
| [`auto_ref_assignment`](docs/checks/bugs.md#auto_ref_assignment) | Assignment to auto-ref function parameters | on |
| [`backwards_range`](docs/checks/bugs.md#backwards_range) | Ranges and slices whose start is larger than their end | on |
| [`body_on_disabled_func`](docs/checks/bugs.md#body_on_disabled_func) | Function bodies on disabled functions | on |
| [`builtin_property_names`](docs/checks/bugs.md#builtin_property_names) | Methods or properties whose names conflict with built-in properties | on |
| [`catch_control_flow`](docs/checks/bugs.md#catch_control_flow) | Catch clauses that swallow exceptions or only branch on them | off |
| [`constructor`](docs/checks/bugs.md#constructor) | Constructors that are ambiguous or can never use their default arguments | on |
| [`delete`](docs/checks/bugs.md#delete) | Use of the deprecated 'delete' keyword | on |
| [`exception`](docs/checks/bugs.md#exception) | Catch clauses that catch Error or Throwable | on |
| [`http_timeout`](docs/checks/bugs.md#http_timeout) | HTTP requests (std.net.curl, vibe.d) without a timeout | off |
| [`if_else_same`](docs/checks/bugs.md#if_else_same) | If statements whose 'then' block is the same as the 'else' block | on |
| [`incorrect_infinite_range`](docs/checks/bugs.md#incorrect_infinite_range) | Incorrect infinite range definitions | on |
| [`label_var_same_name`](docs/checks/bugs.md#label_var_same_name) | Labels with the same name as variables | on |
| [`lambda_return`](docs/checks/bugs.md#lambda_return) | Unclear lambda syntax | on |
| [`length_subtraction`](docs/checks/bugs.md#length_subtraction) | Subtraction from .length properties | on |
| [`logical_precedence`](docs/checks/bugs.md#logical_precedence) | Confusing logical operator precedence | on |
| [`mismatched_args`](docs/checks/bugs.md#mismatched_args) | Mismatched argument and parameter names | on |
| [`object_const`](docs/checks/bugs.md#object_const) | Non-const opEquals, opCmp, toHash and toString methods | on |
| [`opequals_tohash`](docs/checks/bugs.md#opequals_tohash) | Types that define only one of opEquals and toHash | on |
| [`static_if_else`](docs/checks/bugs.md#static_if_else) | Else if that should be else static if | on |
| [`trust_too_much`](docs/checks/bugs.md#trust_too_much) | @trusted applied to a bigger scope than a single function | on |
| [`unused_result`](docs/checks/bugs.md#unused_result) | Unused function return values | on |
| [`useless_assert`](docs/checks/bugs.md#useless_assert) | Asserts that are always true | on |
| [`vcall_in_ctor`](docs/checks/bugs.md#vcall_in_ctor) | Virtual calls in the class constructors | on |

#### [Unused and redundant code](docs/checks/unused.md)

Code that can be removed without changing what the program does.

| Check | Looks for | Default |
|---|---|---|
| [`could_be_immutable`](docs/checks/unused.md#could_be_immutable) | Variables that could be declared immutable | on |
| [`final_attribute`](docs/checks/unused.md#final_attribute) | Useless usage of the final attribute | on |
| [`redundant_attributes`](docs/checks/unused.md#redundant_attributes) | Redundant attributes | on |
| [`redundant_parens`](docs/checks/unused.md#redundant_parens) | Redundant parenthesis | on |
| [`redundant_storage_classes`](docs/checks/unused.md#redundant_storage_classes) | Redundant storage classes on variable declarations | on |
| [`unused_imports`](docs/checks/unused.md#unused_imports) | Selective or renamed imports whose names are never used | off |
| [`unused_label`](docs/checks/unused.md#unused_label) | Unused labels | on |
| [`unused_parameter`](docs/checks/unused.md#unused_parameter) | Unused function parameters | on |
| [`unused_variable`](docs/checks/unused.md#unused_variable) | Unused variables | on |
| [`useless_initializer`](docs/checks/unused.md#useless_initializer) | Useless user defined initializers | off |

#### [Formatting and layout](docs/checks/formatting.md)

Where braces, blank lines, attributes and declarations go.

| Check | Looks for | Default |
|---|---|---|
| [`alias_syntax`](docs/checks/formatting.md#alias_syntax) | Uses of the old-style alias syntax | on |
| [`allman_braces`](docs/checks/formatting.md#allman_braces) | Braces that are not on their own line | off |
| [`always_curly`](docs/checks/formatting.md#always_curly) | Control statements whose body has no braces | off |
| [`attribute_line`](docs/checks/formatting.md#attribute_line) | Function attributes on their own line after the parameter list | off |
| [`call_wrap`](docs/checks/formatting.md#call_wrap) | Calls wrapped inside their arguments instead of before their member chain | off |
| [`callee_below_caller`](docs/checks/formatting.md#callee_below_caller) | Module-level functions declared above the function that first calls them | off |
| [`declaration_spacing`](docs/checks/formatting.md#declaration_spacing) | Missing or extra blank lines around declarations with a body, and repeated ones elsewhere | off |
| [`declare_near_use`](docs/checks/formatting.md#declare_near_use) | Local variables declared far from their first use | off |
| [`function_attribute`](docs/checks/formatting.md#function_attribute) | Poor placement of function attributes | on |
| [`if_constraints_indent`](docs/checks/formatting.md#if_constraints_indent) | Template constraints that are not indented like their function | off |
| [`imports_sortedness`](docs/checks/formatting.md#imports_sortedness) | Imports that are not sorted | off |
| [`local_import`](docs/checks/formatting.md#local_import) | Local imports that are too broad. Only accurate when checking code used with D versions older than 2.071.0 | off |
| [`long_line`](docs/checks/formatting.md#long_line) | Lines longer than `max_line_length` characters | on |
| [`number_style`](docs/checks/formatting.md#number_style) | Long number literals without underscores | on |
| [`statement_spacing`](docs/checks/formatting.md#statement_spacing) | Control statements without a blank line before or after them | off |

#### [Naming](docs/checks/naming.md)

Names of modules, types, functions and variables.

| Check | Looks for | Default |
|---|---|---|
| [`module_name_matches_file`](docs/checks/naming.md#module_name_matches_file) | Module declarations that do not match the file path | off |
| [`negative_names`](docs/checks/naming.md#negative_names) | Negatively phrased names such as isNotReady | off |
| [`style`](docs/checks/naming.md#style) | Names that do not follow the Phobos style guide | on |
| [`vague_names`](docs/checks/naming.md#vague_names) | Vague names such as data, temp or obj | off |

#### [Complexity and control flow](docs/checks/complexity.md)

Functions that branch, nest or chain more than a reader can follow.

| Check | Looks for | Default |
|---|---|---|
| [`cyclomatic_complexity`](docs/checks/complexity.md#cyclomatic_complexity) | Functions with a high cyclomatic complexity | off |
| [`early_return`](docs/checks/complexity.md#early_return) | Functions whose whole body is a single if statement | off |
| [`else_if_chain`](docs/checks/complexity.md#else_if_chain) | If/else if chains whose every branch assigns the same target or returns | off |
| [`enforce`](docs/checks/complexity.md#enforce) | If statements that only throw, which could use enforce | off |
| [`max_boolean_operators`](docs/checks/complexity.md#max_boolean_operators) | Conditions with too many && and \|\| operators | off |
| [`max_file_lines`](docs/checks/complexity.md#max_file_lines) | Files with more lines than the limit, which are harder to navigate and tend to mix responsibilities | off |
| [`member_chain`](docs/checks/complexity.md#member_chain) | Long member access chains (Law of Demeter) | off |
| [`nested_if`](docs/checks/complexity.md#nested_if) | If statements nested inside other if statements | off |
| [`nested_loop`](docs/checks/complexity.md#nested_loop) | Loops nested inside other loops | off |
| [`param_mutation`](docs/checks/complexity.md#param_mutation) | Assignments to function parameters | off |
| [`polymorphism`](docs/checks/complexity.md#polymorphism) | Switch statements and if chains that dispatch on a tag field such as kind | off |

#### [Design and structure](docs/checks/design.md)

How modules, types and parameters are divided.

| Check | Looks for | Default |
|---|---|---|
| [`cross_layer_import`](docs/checks/design.md#cross_layer_import) | Imports that break the module layering declared in layers.json | off |
| [`duplicate_code`](docs/checks/design.md#duplicate_code) | Structurally duplicated code, even when names differ | off |
| [`explicit_return_type`](docs/checks/design.md#explicit_return_type) | Auto return types on functions whose return type can be named | off |
| [`feature_envy`](docs/checks/design.md#feature_envy) | Methods that use another object's members more than their own | off |
| [`flag_params`](docs/checks/design.md#flag_params) | Bool parameters and bare true or false arguments | off |
| [`forbidden_imports`](docs/checks/design.md#forbidden_imports) | Imports of modules listed in forbidden_imports | off |
| [`forwarding_class`](docs/checks/design.md#forwarding_class) | Final classes that only forward every call to a single field | off |
| [`hidden_concept`](docs/checks/design.md#hidden_concept) | Private members, accessors, field clumps and private helpers that hint at a hidden concept | off |
| [`hybrid_class`](docs/checks/design.md#hybrid_class) | Classes that mix public mutable fields with methods | off |
| [`parameter_clump`](docs/checks/design.md#parameter_clump) | Parameter groups shared by several functions, and runs of same-typed primitive parameters | off |
| [`public_import_only_module`](docs/checks/design.md#public_import_only_module) | Modules that only contain public imports, outside package.d | off |

#### [Tests](docs/checks/tests.md)

How unit tests are named, written and annotated.

| Check | Looks for | Default |
|---|---|---|
| [`assert_without_msg`](docs/checks/tests.md#assert_without_msg) | Asserts without an explanatory message | off |
| [`explicitly_annotated_unittests`](docs/checks/tests.md#explicitly_annotated_unittests) | Unittests without an explicit @safe or @system | off |
| [`max_asserts`](docs/checks/tests.md#max_asserts) | Unittest blocks with too many asserts | off |
| [`nondeterministic_tests`](docs/checks/tests.md#nondeterministic_tests) | Wall-clock time and unseeded randomness in unittest blocks | off |
| [`test_conditionals`](docs/checks/tests.md#test_conditionals) | If, switch and ?: inside unittests and trial it/describe/describeCredentialsRule calls | off |
| [`test_imports_subject`](docs/checks/tests.md#test_imports_subject) | Test modules that do not import the module they are named after | off |
| [`test_loops`](docs/checks/tests.md#test_loops) | Loops inside unittests and trial it/describe/describeCredentialsRule calls | off |
| [`test_name_should`](docs/checks/tests.md#test_name_should) | "should" in unittest doc comments and trial it/describe names | off |
| [`unittest_string_name`](docs/checks/tests.md#unittest_string_name) | Unittests named with a string attribute instead of a /// comment | off |

#### [Documentation and comments](docs/checks/documentation.md)

Doc comments on public declarations and the comments inside the code.

| Check | Looks for | Default |
|---|---|---|
| [`closing_brace_comment`](docs/checks/documentation.md#closing_brace_comment) | Comments after closing braces such as } // end if | off |
| [`commented_code`](docs/checks/documentation.md#commented_code) | Comments that contain D code | off |
| [`has_public_example`](docs/checks/documentation.md#has_public_example) | Public declarations without a documented unittest | off |
| [`max_comment_lines`](docs/checks/documentation.md#max_comment_lines) | Comments longer than the limit set for their kind | off |
| [`properly_documented_public_functions`](docs/checks/documentation.md#properly_documented_public_functions) | Public functions with missing or wrong Params, Returns or Throws docs | off |
| [`undocumented_declaration`](docs/checks/documentation.md#undocumented_declaration) | Undocumented public declarations | on |
| [`unittest_follows_function`](docs/checks/documentation.md#unittest_follows_function) | Documented unittests that test another declaration than the one above them, because the docs show a unittest as the example of the declaration above it | off |

#### [Performance](docs/checks/performance.md)

Hidden allocations and indirection in code that has to be fast.

| Check | Looks for | Default |
|---|---|---|
| [`append_in_loop`](docs/checks/performance.md#append_in_loop) | `~=` inside loops on arrays without an earlier `reserve` call | off |
| [`array_iteration`](docs/checks/performance.md#array_iteration) | `foreach` over `.array`, which copies a range only to iterate it | off |
| [`enum_array_literal`](docs/checks/performance.md#enum_array_literal) | Array literals that cause unnecessary allocation | on |
| [`missing_nogc`](docs/checks/performance.md#missing_nogc) | Functions not marked @nogc, skipping those whose attributes are inferred | off |
| [`non_final_class`](docs/checks/performance.md#non_final_class) | Classes that are neither final nor abstract and are not extended in their module | off |
| [`raw_loop`](docs/checks/performance.md#raw_loop) | Range algorithms called with a lambda that a plain loop can replace | off |
<!-- config-reference:end -->

## Editors

### Visual Studio Code

The [code-d](https://marketplace.visualstudio.com/items?itemName=webfreak.code-d) extension shows lint results
while you edit. Its language server, [serve-d](https://github.com/Pure-D/serve-d), has the linter built in, so
installing the `dlint` program does not change what the editor shows. The released serve-d uses D-Scanner.

To see dlint results, you need a serve-d that is built with dlint. Point code-d at it in your settings:

```json
{
  "d.servedPath": "/path/to/serve-d",
  "d.enableLinting": true,
  "d.enableStaticLinting": true
}
```

That serve-d finds the same configuration file as the command line.

### Other tools

Editors and scripts can read the results as JSON. The report includes fixes that are cheap to compute:

```sh
dlint --report source/
```

To get the fixes for one position, pass a line and column, or a byte offset:

```sh
dlint --resolveMessage 11:3 file.d
dlint --resolveMessage b512 file.d
```

The answer is a list of fixes. Each replacement has a byte range, where the end is not included, and the new text:

```json
[
  {
    "name": "Make function const",
    "replacements": [
      {"range": [10, 14], "newText": "const "}
    ]
  }
]
```

Replacements are sorted and do not overlap. Apply them from last to first, so earlier offsets stay valid.

If you use dlint as a library, call `analyzeSource` from `dscanner.analysis.rundmd` to lint text that is not
saved yet, and `findProjectConfig` and `readConfigFile` from `dscanner.config_files` to load the configuration.

## Continuous integration

The `github` format adds the results to pull requests as annotations:

```yaml
- uses: dlang-community/setup-dlang@v2
- run: dub fetch dlint
- run: dub run dlint -- lint -f github source/
```

You can also write your own format. Run `dlint --help` for all the placeholders:

```sh
dlint lint -f '{filepath}({line}:{column})[{type}]: {message}' source/
```

For SonarQube, write a report in its
[generic issue format](https://docs.sonarsource.com/sonarqube-server/latest/analyzing-source-code/importing-external-issues/generic-issue-import-format/)
and set `sonar.externalIssuesReportPaths` to that file:

```sh
dlint --reportFormat sonarQubeGenericIssueData . > sonar-issues.json
```

## Moving from D-Scanner

Install dlint and run `dlint` instead of `dscanner`. Your configuration keeps working: dlint looks in each folder
for `dlint.yaml`, `dlint.yml`, `dscanner.yaml`, `dscanner.yml` and `dscanner.ini`, and uses the first one it finds.

To move from `dscanner.ini` to YAML, run `dlint --convertConfig`. It writes a `dlint.yaml` with the same behavior
next to the old file, which you can then delete. It never overwrites an existing YAML configuration.

Some names did not change, so existing code and tools keep working:

| Name | Where it is used |
|---|---|
| `dscanner.style.long_line` and the other check keys | `nolint` attributes, reports and editor settings |
| `--reportFormat dscanner` | The default JSON report |
| `dscanner.*` D modules | Programs that use the linter as a library |

A `dscanner.ini` also keeps the formatting defaults of D-Scanner: tabs, width 4 and `allman` braces. A YAML file
starts from spaces, width 2 and `otbs`.

## Other commands

| Command | What it prints |
|---|---|
| `dlint --imports file.d` | The modules that a file imports. Add `-I` folders to print their paths |
| `dlint --recursiveImports -I source file.d` | The same, including the imports of imports |
| `dlint --declaration Name source/` | Where a symbol is declared |
| `dlint --outline file.d` | The declarations in a file |
| `dlint --sloc source/` | The number of logical lines of code |
| `dlint --tokenCount source/` | The number of tokens |
| `dlint --ctags source/` | Tags for Vim and other editors |
| `dlint --etags source/` | Tags for Emacs. `--etagsAll` adds private and package declarations |
| `dlint --highlight file.d` | The file as HTML with syntax highlighting. `--theme` picks the colors |
| `dlint --ast file.d` | The syntax tree as XML |

`dlint --help` lists every option.

## Contributing

Bug reports and pull requests are welcome in the [issue tracker](https://github.com/gedaiu/dlint/issues).

Clone with `--recursive`, or run `git submodule update --init --recursive` afterwards. Then run the tests:

```sh
make test          # unit tests
bash tests/it.sh   # tests of the command line
make lint          # dlint checks its own code
```

On Windows, use `build.bat` and `build.bat test`.

The check reference in this file and in `docs/checks` is generated. After changing a check, update it with
`bin/dlint --configReference README.md`.

## Credits and license

dlint is based on D-Scanner, created by Brian Schott and maintained by the
[dlang-community](https://github.com/dlang-community). It is available under the
[Boost Software License 1.0](LICENSE_1_0.txt).
