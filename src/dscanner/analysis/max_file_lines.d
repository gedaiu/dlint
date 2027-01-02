module dscanner.analysis.max_file_lines;

import dscanner.analysis.base;
import dscanner.analysis.source_range : Comments, SourceToken, endsLineBreak, isWhitespace, lineStartOf, tokensFrom,
	unittestExtents;
import dmd.tokens : TOK;
import std.algorithm.comparison : among, min;
import std.algorithm.searching : startsWith;
import std.array : appender;
import std.format : format;
import std.string : strip, stripRight;

/// Reports the first line past the limit, counting the physical lines of the source text.
extern (C++) final class MaxFileLinesCheck(AST) : BaseAnalyzerDmd
{
	alias visit = BaseAnalyzerDmd.visit;
	mixin AnalyzerInfo!"max_file_lines_check";

	enum string KEY = "dscanner.style.max_file_lines";
	enum string MESSAGE = "File has %s lines%s; the maximum is %s.";

	immutable int maxLines;

	extern (D) this(string fileName, TestCode testCode = TestCode.analyse, int maxLines = 500)
	{
		super(fileName, testCode);
		this.maxLines = maxLines;
	}

	override void visit(AST.Module mod)
	{
		const isSkippingTests = testCode == TestCode.skip;
		auto text = SourceText(source);
		const lines = isSkippingTests ? text.linesOutsideUnittests : text.lines;

		if (lines.length <= maxLines)
		{
			return;
		}

		const counted = isSkippingTests ? " outside unittest blocks" : "";
		addErrorMessage(text.contentOf(lines[maxLines]), KEY,
			format!MESSAGE(lines.length, counted, maxLines));
	}
}

/// The physical lines of a file, as `[start, end)` offsets that include the line break
private struct SourceText
{
	const(char)[] source;

	size_t[2][] lines()
	{
		auto found = appender!(size_t[2][])();
		size_t start;

		foreach (index; 0 .. source.length)
		{
			const isFirstOfPair = source[index .. $].startsWith("\r\n");

			if (!endsLineBreak(source, index) || isFirstOfPair)
			{
				continue;
			}

			const size_t[2] line = [start, index + 1];
			found.put(line);
			start = index + 1;
		}

		if (start < source.length)
		{
			const size_t[2] line = [start, source.length];
			found.put(line);
		}

		return found.data;
	}

	/// The lines that hold something besides unittest blocks and the comments that trail them
	size_t[2][] linesOutsideUnittests()
	{
		const unittests = unittestDeclarations();
		auto remainder = source.dup;

		foreach (range; unittests)
		{
			blankOut(remainder[range[0] .. range[1]]);
		}

		auto kept = appender!(size_t[2][])();

		foreach (line; lines)
		{
			const rest = remainder[line[0] .. line[1]].strip;
			const isBlankedOrComment = rest.length == 0 || rest.startsWith("//");

			if (!isBlankedOrComment || !overlaps(unittests, line))
			{
				kept.put(line);
			}
		}

		return kept.data;
	}

	/// The line without its surrounding whitespace
	size_t[2] contentOf(const size_t[2] line)
	{
		const text = source[line[0] .. line[1]];
		const end = line[0] + text.stripRight.length;
		return [end - text.strip.length, end];
	}

	/// Every unittest block, from its doc comment or first attribute to the closing brace
	size_t[2][] unittestDeclarations()
	{
		auto extents = unittestExtents(source);
		size_t next;
		size_t prefix = size_t.max;

		foreach (token; tokensFrom(source, 0, Comments.include))
		{
			if (next == extents.length)
			{
				break;
			}

			if (token.start == extents[next][0])
			{
				extents[next][0] = min(prefix, token.start);
				next++;
				prefix = size_t.max;
				continue;
			}

			if (token.value.among(TOK.leftCurly, TOK.rightCurly, TOK.semicolon, TOK.colon))
			{
				prefix = size_t.max;
				continue;
			}

			if (prefix == size_t.max && (token.value != TOK.comment || isOwnDocComment(token)))
			{
				prefix = token.start;
			}
		}

		return extents;
	}

	bool isOwnDocComment(SourceToken comment)
	{
		const text = source[comment.start .. comment.end];
		const isDocComment = text.startsWith("///", "/++") || (text.startsWith("/**") && text != "/**/");
		return isDocComment && isWhitespace(source[lineStartOf(source, comment.start) .. comment.start]);
	}

	static bool overlaps(const size_t[2][] ranges, const size_t[2] line)
	{
		foreach (range; ranges)
		{
			if (range[0] < line[1] && range[1] > line[0])
			{
				return true;
			}
		}

		return false;
	}

	/// Replaces everything but the line breaks with spaces
	static void blankOut(char[] text)
	{
		foreach (ref character; text)
		{
			if (character != '\n' && character != '\r')
			{
				character = ' ';
			}
		}
	}
}

version (unittest)
{
	import dscanner.analysis.config : Check, disabledConfig, StaticAnalysisConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;

	private StaticAnalysisConfig limitedTo(int maxLines, string level = Check.enabled)
	{
		auto config = disabledConfig();
		config.max_file_lines_check = level;
		config.max_file_lines = maxLines;
		return config;
	}
}

/// max_file_lines is off by default with a limit of 500
unittest
{
	const StaticAnalysisConfig config;

	assert(config.max_file_lines_check == Check.disabled);
	assert(config.max_file_lines == 500);
}

/// A file with exactly the maximum number of lines is accepted
unittest
{
	const sac = limitedTo(3);

	assertAnalyzerWarnings("int a;\nint b;\nint c;", sac);
	assertAnalyzerWarnings("int a;\nint b;\nint c;\n", sac);
	assertAnalyzerWarnings("int a;\r\nint b;\r\nint c;\r\n", sac);
	assertAnalyzerWarnings("int a;\n", sac);
}

/// With skip_tests, unittest blocks, their attributes and their doc comments are not counted
unittest
{
	const sac = limitedTo(3, Check.skipTests);

	assertAnalyzerWarnings("int a;\nunittest\n{\n\n\tassert(a == 0);\n}\nint b;\nint c;\n", sac);
	assertAnalyzerWarnings("int a;\n/// Doc\n/// more\nunittest\n{\n}\nint b;\nint c;\n", sac);
	assertAnalyzerWarnings("int a;\n/**\n * Doc\n */\n\n@safe\npure unittest\n{\n} // end\nint b;\nint c;\n", sac);
	assertAnalyzerWarnings("int a;\n/++\n Doc\n+/\n@(\"name\") unittest {} unittest {\n}\nint b;\nint c;\n", sac);
	assertAnalyzerWarnings("struct S\n{\n\t/// Doc\n\tunittest\n\t{\n\t}\n}\n", sac);
	assertAnalyzerWarnings("int a;\r\n/// Doc\r\nunittest\r\n{\r\n}\r\nint b;\r\nint c;\r\n", sac);
}

/// A file one line over the maximum is reported at that line
unittest
{
	assertAnalyzerWarnings(
		"int a;\nint b;\nint c;\nint d; // [warn]: File has 4 lines; the maximum is 3.\n", limitedTo(3));
	assertAnalyzerWarnings(
		"int a;\r\nint b;\r\nint c;\r\nint d; // [warn]: File has 4 lines; the maximum is 3.\r\n",
		limitedTo(3));
}

/// Blank and comment lines count, and a long file is reported only once
unittest
{
	assertAnalyzerWarnings(
		"int a;\n\n// note\nint b; // [warn]: File has 6 lines; the maximum is 3.\nint c;\nint d;\n",
		limitedTo(3));
}

/// Lines are counted in the source text, not by `#line` directives or string literals
unittest
{
	assertAnalyzerWarnings("#line 900\nint a;\n", limitedTo(3));
	assertAnalyzerWarnings(
		"string a = \"\n\n\";\nint b; // [warn]: File has 4 lines; the maximum is 3.\n", limitedTo(3));
}

/// A file of 501 lines is reported with the default limit
unittest
{
	import std.array : replicate;

	auto sac = disabledConfig();
	sac.max_file_lines_check = Check.enabled;

	assertAnalyzerWarnings("\n".replicate(499) ~ "int a;\n", sac);
	assertAnalyzerWarnings(
		"\n".replicate(500) ~ "int a; // [warn]: File has 501 lines; the maximum is 500.\n", sac);
}

/// Unittest lines count unless tests are skipped, and so does code next to a unittest
unittest
{
	assertAnalyzerWarnings(
		"int a;\nunittest\n{\n} // [warn]: File has 4 lines; the maximum is 3.\n", limitedTo(3));

	const sac = limitedTo(1, Check.skipTests);
	enum message = " // [warn]: File has 2 lines outside unittest blocks; the maximum is 1.\n";

	assertAnalyzerWarnings("unittest\n{\n}\nint a;\nunittest\n{\n}\nint b;" ~ message, sac);
	assertAnalyzerWarnings("int a;\nint b; unittest {}" ~ message, sac);
	assertAnalyzerWarnings("unittest {}\nint a;\nunittest {} int b;" ~ message, sac);
	assertAnalyzerWarnings("int a; /// about a\nunittest {}\n/* plain */" ~ message, sac);
	assertAnalyzerWarnings("version (unittest)\n\tint a;" ~ message, sac);
}
