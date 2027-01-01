// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          http://www.boost.org/LICENSE_1_0.txt)

module dscanner.rule_summary;

import dscanner.analysis.run : errorFormatMap;
import std.algorithm : max, sort, sum;
import std.array : array, join;
import std.conv : to;
import std.format : format;
import std.range : repeat;
import std.stdio : File;

version (Posix)
{
	import core.sys.posix.unistd : isatty;
}

/// Writes the summary table after the warnings, only for a "pretty" run that a person reads in a terminal.
void printRuleSummary(File output, string errorFormat, const size_t[string] ruleCounts)
{
	const isPretty = errorFormat == errorFormatMap["pretty"];

	if (!isPretty || ruleCounts.length == 0 || !isTerminal(output))
	{
		return;
	}

	output.writeln("\n", ruleSummary(ruleCounts));
}

/// Formats a table of warning counts per rule, or an empty string for no counts.
string ruleSummary(const size_t[string] ruleCounts)
{
	if (ruleCounts.length == 0)
	{
		return "";
	}

	auto rules = ruleCounts.keys;
	rules.sort!((first, second) => ruleCounts[first] != ruleCounts[second]
			? ruleCounts[first] > ruleCounts[second] : first < second);

	size_t nameWidth = "Total".length;

	foreach (rule; rules)
	{
		nameWidth = max(nameWidth, rule.length);
	}

	const countWidth = "Warnings".length;

	string[] lines;
	lines.reserve(rules.length + 3);
	lines ~= format!"%-*s  %s"(nameWidth, "Rule", "Warnings");

	foreach (rule; rules)
	{
		lines ~= format!"%-*s  %*s"(nameWidth, rule, countWidth, ruleCounts[rule]);
	}

	lines ~= '-'.repeat(nameWidth + 2 + countWidth).array.to!string;
	const total = ruleCounts.byValue.sum;
	lines ~= format!"%-*s  %*s"(nameWidth, "Total", countWidth, total);

	return lines.join("\n");
}

/// Whether `output` writes to a terminal, rather than to a pipe or a file.
bool isTerminal(File output)
{
	version (Posix)
	{
		return isatty(output.fileno) != 0;
	}
	else version (Windows)
	{
		return _isatty(output.fileno) != 0;
	}
}

version (Windows)
{
	private extern (C) int _isatty(int fileDescriptor) nothrow @nogc;
}

unittest
{
	size_t[string] ruleCounts;

	assert(ruleSummary(ruleCounts) == "");
}

unittest
{
	const size_t[string] ruleCounts = ["style_check": 7];
	const expected = "Rule         Warnings\n"
		~ "style_check         7\n"
		~ "---------------------\n"
		~ "Total               7";

	assert(ruleSummary(ruleCounts) == expected, ruleSummary(ruleCounts));
}

unittest
{
	const expected = "Rule                     Warnings\n"
		~ "statement_spacing_check       142\n"
		~ "style_check                     7\n"
		~ "unused_variable_check           7\n"
		~ "---------------------------------\n"
		~ "Total                         156";
	const size_t[string] ruleCounts = [
		"style_check": 7,
		"unused_variable_check": 7,
		"statement_spacing_check": 142
	];

	assert(ruleSummary(ruleCounts) == expected, ruleSummary(ruleCounts));
}
