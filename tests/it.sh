#!/bin/bash

set -eu -o pipefail

function section {
	e=$'\e'
	if [ ! -z "${GITHUB_ACTION:-}" ]; then
		echo "::endgroup::"
		echo "::group::$@"
	else
		echo "$e[1m$@$e[m"
	fi
}

function error {
	echo $'\e[31;1mTests have failed.\e[m'
	exit 1
}

function cleanup {
	if [ ! -z "${GITHUB_ACTION:-}" ]; then
		echo "::endgroup::"
	fi
}

DLINT_DIR="$(dirname -- $( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd ))"

if [ ! -z "${GITHUB_ACTION:-}" ]; then
	echo "::group::Building dlint"
fi

trap cleanup EXIT
trap error ERR

if [ -z "${CI:-}" ]; then
	dub build --root="$DLINT_DIR"
fi

cd "$DLINT_DIR/tests"

# IDE APIs
# --------
# checking that reporting format stays consistent or only gets extended
diff <(../bin/dlint --report it/autofix_ide/source_autofix.d | jq -S .) <(jq -S . it/autofix_ide/source_autofix.report.json)

diff <(../bin/dlint --resolveMessage b16 it/autofix_ide/source_autofix.d | jq -S .) <(jq -S . it/autofix_ide/source_autofix.autofix.json)

# CLI tests
# ---------
# check that `dlint fix` works as expected
section '1. test no changes if EOFing'
cp -v it/autofix_cli/source.d it/autofix_cli/test.d
printf "" | ../bin/dlint fix it/autofix_cli/test.d
diff it/autofix_cli/test.d it/autofix_cli/source.d
section '2. test no changes for simple enter pressing'
cp -v it/autofix_cli/source.d it/autofix_cli/test.d
printf "\n" | ../bin/dlint fix it/autofix_cli/test.d
diff it/autofix_cli/test.d it/autofix_cli/source.d
section '2.1. test no changes entering 0'
cp -v it/autofix_cli/source.d it/autofix_cli/test.d
printf "0\n" | ../bin/dlint fix it/autofix_cli/test.d
diff it/autofix_cli/test.d it/autofix_cli/source.d
section '3. test change applies automatically with --applySingle'
cp -v it/autofix_cli/source.d it/autofix_cli/test.d
../bin/dlint fix --applySingle it/autofix_cli/test.d | grep -F 'Writing changes to it/autofix_cli/test.d'
diff it/autofix_cli/test.d it/autofix_cli/fixed.d
section '4. test change apply when entering "1"'
cp -v it/autofix_cli/source.d it/autofix_cli/test.d
printf "1\n" | ../bin/dlint fix it/autofix_cli/test.d | grep -F 'Writing changes to it/autofix_cli/test.d'
diff it/autofix_cli/test.d it/autofix_cli/fixed.d
section '5. test invalid selection reasks what to apply'
cp -v it/autofix_cli/source.d it/autofix_cli/test.d
printf "2\n-1\n1000\na\n1\n" | ../bin/dlint fix it/autofix_cli/test.d | grep -F 'Writing changes to it/autofix_cli/test.d'
diff it/autofix_cli/test.d it/autofix_cli/fixed.d

# check that `dlint @myargs.rst` reads arguments from file
section "Test @myargs.rst"
echo "-f" > "myargs.rst"
echo "github" >> "myargs.rst"
echo "lint" >> "myargs.rst"
echo "it/singleissue.d" >> "myargs.rst"
diff it/singleissue_github.txt <(../bin/dlint "@myargs.rst")
rm "myargs.rst"

# check that `dlint` and `dlint lint` need a configuration file in the current folder or a parent
section "Test lint fails without a configuration file"
PROJECT_DIR="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/dlint.XXXXXX")"
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd -P)"
if [ "${RUNNER_OS:-}" == "Windows" ]; then
	PROJECT_DIR="$(cygpath -m "$PROJECT_DIR")"
fi

# runs dlint with forward slashes and Unix line endings in its output, so that the checks below hold on Windows
function dlint {
	if [ "${RUNNER_OS:-}" != "Windows" ]; then
		"$DLINT_DIR/bin/dlint" "$@"
		return
	fi

	local status=0
	"$DLINT_DIR/bin/dlint" "$@" > "$PROJECT_DIR/stdout.raw" 2> "$PROJECT_DIR/stderr.raw" || status=$?
	tr '\\' '/' < "$PROJECT_DIR/stdout.raw" | tr -d '\r'
	tr '\\' '/' < "$PROJECT_DIR/stderr.raw" | tr -d '\r' >&2
	return "$status"
}

mkdir -p "$PROJECT_DIR/project/source/nested" "$PROJECT_DIR/project/.hidden"
cp it/singleissue.d "$PROJECT_DIR/project/source/nested/singleissue.d"
cp it/singleissue.d "$PROJECT_DIR/project/.hidden/singleissue.d"
for COMMAND in "" "lint"; do
	if (cd "$PROJECT_DIR/project/source" && dlint $COMMAND 2> "$PROJECT_DIR/error.txt"); then
		echo "dlint $COMMAND succeeded without a configuration file"
		false
	fi
	grep -F "No dlint.yaml found in $PROJECT_DIR/project/source or any of its parent folders." "$PROJECT_DIR/error.txt"
done

# check that bare `dlint` lints every subfolder of the current folder with the dscanner.ini of a parent
section "Test bare dlint lints the current folder"
cp dscanner.ini "$PROJECT_DIR/project/dscanner.ini"
EXPECTED="::warning file=./nested/singleissue.d,line=1,endLine=1,col=5,endColumn=20,title=Warning (style_check)::Variable name 'NonMatchingName' does not match style guidelines."
diff <(echo "$EXPECTED") <(cd "$PROJECT_DIR/project/source" && dlint -f github)
grep -F "nested/singleissue.d(1:5)" <(cd "$PROJECT_DIR/project/source" && dlint)

# check that piped output, which other programs read, has no rule summary table
section "Test piped output has no rule summary"
status=0
(cd "$PROJECT_DIR/project/source" && dlint > "$PROJECT_DIR/output.txt") || status=$?
if [ "$status" -ne 1 ]; then
	echo "piped dlint exited with code $status instead of 1"
	false
fi
grep -F "Variable name 'NonMatchingName'" "$PROJECT_DIR/output.txt"
if grep -E "^Rule +Warnings" "$PROJECT_DIR/output.txt"; then
	echo "dlint printed a rule summary into a pipe"
	false
fi

# Windows has no pseudo terminals for python to open
if [ "${RUNNER_OS:-}" != "Windows" ]; then
	# runs dlint in a pseudo terminal that gets no input, keeps its exit status and gives up after a minute
	function terminal_dlint {
		python3 -c 'import os, pty, signal, sys
signal.alarm(60)
sys.exit(os.waitstatus_to_exitcode(pty.spawn(sys.argv[1:])))' "$DLINT_DIR/bin/dlint" "$@" < /dev/null | tr -d '\r'
	}

	# check that the formats other programs read have no rule summary, even in a terminal
	for FORMAT in "-f github" "-S"; do
		section "Test dlint $FORMAT in a terminal has no rule summary"
		status=0
		(cd "$PROJECT_DIR/project/source" && terminal_dlint $FORMAT > "$PROJECT_DIR/output.txt") || status=$?
		if [ "$status" -ne 1 ]; then
			echo "dlint $FORMAT exited with code $status instead of 1"
			false
		fi
		grep -F "Variable name 'NonMatchingName'" "$PROJECT_DIR/output.txt"
		if grep -E "^Rule +Warnings" "$PROJECT_DIR/output.txt"; then
			echo "dlint $FORMAT printed a rule summary"
			false
		fi
	done

	# check that a terminal run ends with the warning counts per rule
	section "Test bare dlint in a terminal ends with a rule summary"
	status=0
	(cd "$PROJECT_DIR/project/source" && terminal_dlint > "$PROJECT_DIR/output.txt") || status=$?
	if [ "$status" -ne 1 ]; then
		echo "dlint in a terminal exited with code $status instead of 1"
		false
	fi
	SUMMARY="Rule         Warnings
style_check         1
---------------------
Total               1"
	if ! diff <(echo "$SUMMARY") <(tail -n 4 "$PROJECT_DIR/output.txt"); then
		echo "dlint did not end its terminal output with the rule summary"
		false
	fi
fi

# check that `dlint --convertConfig` needs a dscanner.ini and never overwrites a dlint.yaml
section "Test convertConfig refuses a missing dscanner.ini and an existing dlint.yaml"
mkdir "$PROJECT_DIR/empty"
if (cd "$PROJECT_DIR/empty" && dlint --convertConfig 2> "$PROJECT_DIR/error.txt"); then
	echo "dlint --convertConfig succeeded without a dscanner.ini"
	false
fi
grep -F "No dscanner.ini found in $PROJECT_DIR/empty or any of its parent folders." "$PROJECT_DIR/error.txt"
(cd "$PROJECT_DIR/project/source" && dlint --convertConfig) | grep -F "Wrote $PROJECT_DIR/project/dlint.yaml."
if (cd "$PROJECT_DIR/project/source" && dlint --convertConfig 2> "$PROJECT_DIR/error.txt"); then
	echo "dlint --convertConfig overwrote a dlint.yaml"
	false
fi
grep -F "$PROJECT_DIR/project/dlint.yaml already exists." "$PROJECT_DIR/error.txt"

# check that the converted dlint.yaml reports what the dscanner.ini reported
section "Test the converted dlint.yaml lints like the dscanner.ini"
rm "$PROJECT_DIR/project/dscanner.ini"
diff <(echo "$EXPECTED") <(cd "$PROJECT_DIR/project/source" && dlint -f github)

# check that a dlint.yaml wins over a dscanner.ini and that its mistakes are reported with a position
section "Test dlint.yaml wins over dscanner.ini and reports unknown checks"
cp dscanner.ini "$PROJECT_DIR/project/dscanner.ini"
printf 'checks:\n  style:\n    enabled: false\n' > "$PROJECT_DIR/project/dlint.yaml"
if grep -F "style_check" <(cd "$PROJECT_DIR/project/source" && dlint -f github); then
	echo "dscanner.ini was used although a dlint.yaml disables style"
	false
fi
printf 'checks:\n  stile:\n    enabled: false\n' > "$PROJECT_DIR/project/dlint.yaml"
if (cd "$PROJECT_DIR/project/source" && dlint 2> "$PROJECT_DIR/error.txt"); then
	echo "dlint accepted the unknown check stile"
	false
fi
grep -F "$PROJECT_DIR/project/dlint.yaml(2:3): unknown check \`stile\`" "$PROJECT_DIR/error.txt"

# check that projects that come from D-Scanner keep working and that nothing overrides their configuration silently
section "Test convertConfig refuses an existing dscanner.yaml"
mkdir "$PROJECT_DIR/legacy"
cp it/singleissue.d "$PROJECT_DIR/legacy/singleissue.d"
cp dscanner.ini "$PROJECT_DIR/legacy/dscanner.ini"
LEGACY_EXPECTED="${EXPECTED/nested\/}"
printf 'checks:\n  style:\n    enabled: true\n' > "$PROJECT_DIR/legacy/dscanner.yaml"
if (cd "$PROJECT_DIR/legacy" && dlint --convertConfig 2> "$PROJECT_DIR/error.txt"); then
	echo "dlint --convertConfig ignored a dscanner.yaml"
	false
fi
grep -F "$PROJECT_DIR/legacy/dscanner.yaml already exists." "$PROJECT_DIR/error.txt"

section "Test a dscanner.yaml is used until there is a dlint.yaml"
rm "$PROJECT_DIR/legacy/dscanner.ini"
diff <(echo "$LEGACY_EXPECTED") <(cd "$PROJECT_DIR/legacy" && dlint -f github | grep -F "style_check")
printf 'checks:\n  style:\n    enabled: false\n' > "$PROJECT_DIR/legacy/dlint.yaml"
if grep -F "style_check" <(cd "$PROJECT_DIR/legacy" && dlint -f github); then
	echo "dscanner.yaml was used although a dlint.yaml disables style"
	false
fi

# check that a layers.json that is no layer configuration is reported in one message, not as a crash
section "Test a foreign layers.json is reported without a stack trace"
printf 'checks:\n  cross_layer_import:\n    enabled: true\n' > "$PROJECT_DIR/project/dlint.yaml"
echo '{"layers": {"building": {"fields": {"render_height": "height"}}}}' > "$PROJECT_DIR/project/layers.json"
if (cd "$PROJECT_DIR/project/source" && dlint > /dev/null 2> "$PROJECT_DIR/error.txt"); then
	echo "dlint accepted a layers.json that is no layer configuration"
	false
fi
grep -F "$PROJECT_DIR/project/layers.json: \`layers.building.fields\` has unknown key(s) render_height" "$PROJECT_DIR/error.txt"
grep -F "set \`cross_layer_import.layers_file\` in dlint.yaml" "$PROJECT_DIR/error.txt"
if grep -F "??:?" "$PROJECT_DIR/error.txt"; then
	echo "dlint printed a stack trace for a foreign layers.json"
	false
fi
# check that files that do not parse are reported and the run goes on to the next file
section "Test files that do not parse are reported without a crash"
mkdir "$PROJECT_DIR/broken"
printf 'import std.\n' > "$PROJECT_DIR/broken/a_unfinished.d"
printf 'void main()\n{\n}\n' > "$PROJECT_DIR/broken/b_fine.d"
printf 'struct UDA{int a;} @UDA(' > "$PROJECT_DIR/broken/a_unfinished_attribute.d"
printf 'void main()\n{\n\tif (!(a[0][0]). ){}\n}\n' > "$PROJECT_DIR/broken/a_unfinished_member.d"
printf '\xc3\n' > "$PROJECT_DIR/broken/a_cut_utf8.d"
printf 'checks:\n  unused_imports:\n    enabled: true\n  declaration_spacing:\n    enabled: true\n'\
'  max_boolean_operators:\n    enabled: true\n' > "$PROJECT_DIR/broken/dlint.yaml"
status=0
(cd "$PROJECT_DIR/broken" && dlint > "$PROJECT_DIR/output.txt" 2>&1) || status=$?
if [ "$status" -gt 1 ]; then
	echo "dlint died with exit code $status on a file that does not parse"
	false
fi
grep -F "./a_unfinished.d(2): Error: identifier expected following \`package\`" "$PROJECT_DIR/output.txt"
grep -F "./a_unfinished_attribute.d(1): Error:" "$PROJECT_DIR/output.txt"
grep -F "./a_unfinished_member.d(3): Error:" "$PROJECT_DIR/output.txt"

# check that a file in an encoding dlint can not read is reported and skipped
section "Test a UTF-16 file is reported and the next files are linted"
rm "$PROJECT_DIR/broken/"*.d
printf '\xff\xfei\x00n\x00t\x00' > "$PROJECT_DIR/broken/a_utf16.d"
printf 'int value;\n' > "$PROJECT_DIR/broken/c_undocumented.d"
printf 'checks:\n  undocumented_declaration:\n    enabled: true\n' > "$PROJECT_DIR/broken/dlint.yaml"
status=0
(cd "$PROJECT_DIR/broken" && dlint > "$PROJECT_DIR/output.txt" 2>&1) || status=$?
if [ "$status" -gt 1 ]; then
	echo "dlint died with exit code $status on a UTF-16 file"
	false
fi
grep -F "dlint does not support utf16le-encoded files (./a_utf16.d)" "$PROJECT_DIR/output.txt"
grep -F "./c_undocumented.d(1:5)" "$PROJECT_DIR/output.txt"
if grep -F "EncodingException" "$PROJECT_DIR/output.txt"; then
	echo "dlint printed a stack trace for a UTF-16 file"
	false
fi

# check that a file with more errors than dmd's error limit does not end the run
section "Test a file past the error limit does not stop the next files"
for line in $(seq 1 30); do echo 'int ;'; done > "$PROJECT_DIR/broken/a_many_errors.d"
printf 'int value;\n' > "$PROJECT_DIR/broken/c_undocumented.d"
printf 'checks:\n  undocumented_declaration:\n    enabled: true\n' > "$PROJECT_DIR/broken/dlint.yaml"
status=0
(cd "$PROJECT_DIR/broken" && dlint > "$PROJECT_DIR/output.txt" 2>&1) || status=$?
if [ "$status" -gt 1 ]; then
	echo "dlint died with exit code $status on a file past the error limit"
	false
fi
grep -F "./c_undocumented.d(1:5)" "$PROJECT_DIR/output.txt"
if [ "$(grep -c "a_many_errors.d" "$PROJECT_DIR/output.txt")" -gt 20 ]; then
	echo "dlint printed more than 20 errors for one file"
	false
fi

# lists, sorted, the file of every warning of a dlint run in the folder given first
function linted_files {
	(cd "$1" && shift && dlint -f '{filepath}' "$@") | LC_ALL=C sort
}

IGNORING="$PROJECT_DIR/ignoring"
mkdir -p "$IGNORING/source/a_generated" "$IGNORING/vendor" "$IGNORING/vendored"
for FILE in a_generated.d source/a_generated/table.d source/app.d vendor/a_library.d vendored/library.d; do
	echo 'int value;' > "$IGNORING/$FILE"
done
printf 'checks:\n  undocumented_declaration:\n    enabled: true\n' > "$IGNORING/dlint.yaml"
printf '# third party code\n\nvendor/\n\n# generated code\na_generated.d\nsource/a_generated\n' > "$IGNORING/.dlintignore"

# check that .dlintignore does not apply to the paths named on the command line
section "Test a path listed in .dlintignore is linted when named"
NAMED="a_generated.d
vendor/a_library.d"
if ! diff <(echo "$NAMED") <(linted_files "$IGNORING" lint vendor a_generated.d); then
	echo "dlint did not lint the named paths that .dlintignore lists"
	false
fi

# check that a .dlintignore line names a whole path and not the start of one
section "Test .dlintignore vendor keeps the vendored folder"
if ! grep -Fx "./vendored/library.d" <(linted_files "$IGNORING"); then
	echo "dlint skipped vendored although .dlintignore only lists vendor"
	false
fi

# check that a run without paths skips what .dlintignore lists, relative to its own folder
section "Test bare dlint skips the paths listed in .dlintignore"
KEPT="./source/app.d
./vendored/library.d"
for COMMAND in "" "lint"; do
	if ! diff <(echo "$KEPT") <(linted_files "$IGNORING" $COMMAND); then
		echo "dlint $COMMAND did not skip the paths listed in .dlintignore"
		false
	fi
	if ! diff <(echo "./app.d") <(linted_files "$IGNORING/source" $COMMAND); then
		echo "dlint $COMMAND in a subfolder did not skip the paths listed in .dlintignore"
		false
	fi
done

# check that a run with nothing left to lint succeeds silently and does not fall back to reading stdin
section "Test dlint prints nothing when .dlintignore lists everything"
printf 'a_generated.d\nsource\nvendor\nvendored\n' > "$IGNORING/.dlintignore"
status=0
(cd "$IGNORING" && echo 'int value;' | dlint > "$PROJECT_DIR/output.txt" 2>&1) || status=$?
if [ "$status" -ne 0 ] || [ -s "$PROJECT_DIR/output.txt" ]; then
	echo "dlint with everything ignored exited with code $status and printed:"
	cat "$PROJECT_DIR/output.txt"
	false
fi

# check that --exclude skips the files found by walking a folder
section "Test --exclude skips a folder"
rm "$IGNORING/.dlintignore"
NOT_EXCLUDED="./a_generated.d
./source/a_generated/table.d
./source/app.d
./vendored/library.d"
if ! diff <(echo "$NOT_EXCLUDED") <(linted_files "$IGNORING" --exclude vendor); then
	echo "dlint --exclude vendor did not skip exactly the vendor folder"
	false
fi
if ! diff <(echo "$NOT_EXCLUDED") <(linted_files "$IGNORING" lint --exclude vendor .); then
	echo "dlint lint --exclude vendor . did not skip exactly the vendor folder"
	false
fi

# check that declarators wrapped in an attribute inside a function do not abort the run
section "Test attributed declarators inside a function are linted without a crash"
mkdir "$PROJECT_DIR/declarators"
printf 'void main()\n{\n\textern (C) int first, second;\n\t@(1) int third, fourth;\n\talign(8) int fifth, sixth;\n}\n' \
	> "$PROJECT_DIR/declarators/a_attributed.d"
printf 'int value;\n' > "$PROJECT_DIR/declarators/c_undocumented.d"
printf 'checks:\n  undocumented_declaration:\n    enabled: true\n  callee_below_caller:\n    enabled: true\n' \
	> "$PROJECT_DIR/declarators/dlint.yaml"
status=0
(cd "$PROJECT_DIR/declarators" && dlint > "$PROJECT_DIR/output.txt" 2>&1) || status=$?
if [ "$status" -gt 1 ] || grep -F "AssertError" "$PROJECT_DIR/output.txt"; then
	echo "dlint died with exit code $status on attributed declarators"
	false
fi
grep -F "./c_undocumented.d(1:5)" "$PROJECT_DIR/output.txt"
(cd "$PROJECT_DIR/declarators" && dlint --imports a_attributed.d > "$PROJECT_DIR/output.txt")

rm -r "$PROJECT_DIR"
