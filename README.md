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

dlint exits with status 1 when it finds a problem. It skips hidden folders such as `.dub` and `.git`.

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

The files linked below describe every check, with code that it reports and code that it accepts.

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

Every check is a block with an `enabled` setting. A check that the file leaves out keeps its default. The checks are grouped below, and each group has a file that lists the settings of its checks, with an example of the code each check reports and of the code it accepts.

#### [Bugs and suspicious code](docs/checks/bugs.md)

Code that is likely wrong or that behaves differently from how it reads.

[`asm_style`](docs/checks/bugs.md#asm_style) · [`auto_function`](docs/checks/bugs.md#auto_function) · [`auto_ref_assignment`](docs/checks/bugs.md#auto_ref_assignment) · [`backwards_range`](docs/checks/bugs.md#backwards_range) · [`body_on_disabled_func`](docs/checks/bugs.md#body_on_disabled_func) · [`builtin_property_names`](docs/checks/bugs.md#builtin_property_names) · [`catch_control_flow`](docs/checks/bugs.md#catch_control_flow) · [`constructor`](docs/checks/bugs.md#constructor) · [`delete`](docs/checks/bugs.md#delete) · [`exception`](docs/checks/bugs.md#exception) · [`http_timeout`](docs/checks/bugs.md#http_timeout) · [`if_else_same`](docs/checks/bugs.md#if_else_same) · [`incorrect_infinite_range`](docs/checks/bugs.md#incorrect_infinite_range) · [`label_var_same_name`](docs/checks/bugs.md#label_var_same_name) · [`lambda_return`](docs/checks/bugs.md#lambda_return) · [`length_subtraction`](docs/checks/bugs.md#length_subtraction) · [`logical_precedence`](docs/checks/bugs.md#logical_precedence) · [`mismatched_args`](docs/checks/bugs.md#mismatched_args) · [`object_const`](docs/checks/bugs.md#object_const) · [`opequals_tohash`](docs/checks/bugs.md#opequals_tohash) · [`static_if_else`](docs/checks/bugs.md#static_if_else) · [`trust_too_much`](docs/checks/bugs.md#trust_too_much) · [`unused_result`](docs/checks/bugs.md#unused_result) · [`useless_assert`](docs/checks/bugs.md#useless_assert) · [`vcall_in_ctor`](docs/checks/bugs.md#vcall_in_ctor)

#### [Unused and redundant code](docs/checks/unused.md)

Code that can be removed without changing what the program does.

[`could_be_immutable`](docs/checks/unused.md#could_be_immutable) · [`final_attribute`](docs/checks/unused.md#final_attribute) · [`redundant_attributes`](docs/checks/unused.md#redundant_attributes) · [`redundant_parens`](docs/checks/unused.md#redundant_parens) · [`redundant_storage_classes`](docs/checks/unused.md#redundant_storage_classes) · [`unused_imports`](docs/checks/unused.md#unused_imports) · [`unused_label`](docs/checks/unused.md#unused_label) · [`unused_parameter`](docs/checks/unused.md#unused_parameter) · [`unused_variable`](docs/checks/unused.md#unused_variable) · [`useless_initializer`](docs/checks/unused.md#useless_initializer)

#### [Formatting and layout](docs/checks/formatting.md)

Where braces, blank lines, attributes and declarations go.

[`alias_syntax`](docs/checks/formatting.md#alias_syntax) · [`allman_braces`](docs/checks/formatting.md#allman_braces) · [`always_curly`](docs/checks/formatting.md#always_curly) · [`attribute_line`](docs/checks/formatting.md#attribute_line) · [`call_wrap`](docs/checks/formatting.md#call_wrap) · [`callee_below_caller`](docs/checks/formatting.md#callee_below_caller) · [`declaration_spacing`](docs/checks/formatting.md#declaration_spacing) · [`declare_near_use`](docs/checks/formatting.md#declare_near_use) · [`function_attribute`](docs/checks/formatting.md#function_attribute) · [`if_constraints_indent`](docs/checks/formatting.md#if_constraints_indent) · [`imports_sortedness`](docs/checks/formatting.md#imports_sortedness) · [`local_import`](docs/checks/formatting.md#local_import) · [`long_line`](docs/checks/formatting.md#long_line) · [`number_style`](docs/checks/formatting.md#number_style) · [`statement_spacing`](docs/checks/formatting.md#statement_spacing)

#### [Naming](docs/checks/naming.md)

Names of modules, types, functions and variables.

[`module_name_matches_file`](docs/checks/naming.md#module_name_matches_file) · [`negative_names`](docs/checks/naming.md#negative_names) · [`style`](docs/checks/naming.md#style) · [`vague_names`](docs/checks/naming.md#vague_names)

#### [Complexity and control flow](docs/checks/complexity.md)

Functions that branch, nest or chain more than a reader can follow.

[`cyclomatic_complexity`](docs/checks/complexity.md#cyclomatic_complexity) · [`early_return`](docs/checks/complexity.md#early_return) · [`else_if_chain`](docs/checks/complexity.md#else_if_chain) · [`enforce`](docs/checks/complexity.md#enforce) · [`max_boolean_operators`](docs/checks/complexity.md#max_boolean_operators) · [`member_chain`](docs/checks/complexity.md#member_chain) · [`nested_if`](docs/checks/complexity.md#nested_if) · [`nested_loop`](docs/checks/complexity.md#nested_loop) · [`param_mutation`](docs/checks/complexity.md#param_mutation) · [`polymorphism`](docs/checks/complexity.md#polymorphism)

#### [Design and structure](docs/checks/design.md)

How modules, types and parameters are divided.

[`cross_layer_import`](docs/checks/design.md#cross_layer_import) · [`duplicate_code`](docs/checks/design.md#duplicate_code) · [`explicit_return_type`](docs/checks/design.md#explicit_return_type) · [`feature_envy`](docs/checks/design.md#feature_envy) · [`flag_params`](docs/checks/design.md#flag_params) · [`forbidden_imports`](docs/checks/design.md#forbidden_imports) · [`forwarding_class`](docs/checks/design.md#forwarding_class) · [`hidden_concept`](docs/checks/design.md#hidden_concept) · [`hybrid_class`](docs/checks/design.md#hybrid_class) · [`parameter_clump`](docs/checks/design.md#parameter_clump) · [`public_import_only_module`](docs/checks/design.md#public_import_only_module)

#### [Tests](docs/checks/tests.md)

How unit tests are named, written and annotated.

[`assert_without_msg`](docs/checks/tests.md#assert_without_msg) · [`explicitly_annotated_unittests`](docs/checks/tests.md#explicitly_annotated_unittests) · [`max_asserts`](docs/checks/tests.md#max_asserts) · [`nondeterministic_tests`](docs/checks/tests.md#nondeterministic_tests) · [`test_conditionals`](docs/checks/tests.md#test_conditionals) · [`test_imports_subject`](docs/checks/tests.md#test_imports_subject) · [`test_loops`](docs/checks/tests.md#test_loops) · [`test_name_should`](docs/checks/tests.md#test_name_should) · [`unittest_string_name`](docs/checks/tests.md#unittest_string_name)

#### [Documentation and comments](docs/checks/documentation.md)

Doc comments on public declarations and the comments inside the code.

[`closing_brace_comment`](docs/checks/documentation.md#closing_brace_comment) · [`commented_code`](docs/checks/documentation.md#commented_code) · [`has_public_example`](docs/checks/documentation.md#has_public_example) · [`max_comment_lines`](docs/checks/documentation.md#max_comment_lines) · [`properly_documented_public_functions`](docs/checks/documentation.md#properly_documented_public_functions) · [`undocumented_declaration`](docs/checks/documentation.md#undocumented_declaration)

#### [Performance](docs/checks/performance.md)

Hidden allocations and indirection in code that has to be fast.

[`append_in_loop`](docs/checks/performance.md#append_in_loop) · [`array_iteration`](docs/checks/performance.md#array_iteration) · [`enum_array_literal`](docs/checks/performance.md#enum_array_literal) · [`missing_nogc`](docs/checks/performance.md#missing_nogc) · [`non_final_class`](docs/checks/performance.md#non_final_class) · [`raw_loop`](docs/checks/performance.md#raw_loop)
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
