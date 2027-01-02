//          Copyright Brian Schott (Hackerpilot) 2014.
// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          http://www.boost.org/LICENSE_1_0.txt)

module dscanner.analysis.enumarrayliteral;

import dscanner.analysis.base;
import dscanner.analysis.source_range : balancedEnd, tokensFrom;

/// Reports array literals that allocate when used as enum constants.
extern (C++) final class EnumArrayVisitor(AST) : BaseAnalyzerDmd
{
	alias visit = BaseAnalyzerDmd.visit;
	mixin AnalyzerInfo!"enum_array_literal_check";

	private enum KEY = "dscanner.performance.enum_array_literal";

	bool hasForeignLinkage;

	extern (D) this(string fileName)
	{
		super(fileName);
	}

	override void visit(AST.LinkDeclaration linkDeclaration)
	{
		import dmd.astenums : LINK;

		const wasForeign = hasForeignLinkage;
		hasForeignLinkage = linkDeclaration.linkage != LINK.d;
		super.visit(linkDeclaration);
		hasForeignLinkage = wasForeign;
	}

	override void visit(AST.VarDeclaration vd)
    {
		import dmd.astenums : STC, InitKind;
		import dmd.tokens : TOK;

		if (vd.type || vd._init.kind != InitKind.array || !(vd.storage_class & STC.manifest))
		{
			return super.visit(vd);
		}

		auto fileOffset = vd.loc.fileOffset - 5;
		auto initializer = vd._init;
		const start = initializer.loc.fileOffset;
		size_t[2] range = [start, balancedEnd(source, start, start)];

		const isEnumKeyword = source[fileOffset .. fileOffset + 4] == "enum";
		// replacing `enum` would also retype the later names of `enum a = [1], b = 2;`
		const startsList = tokensFrom(source, range[1]).front.value == TOK.comma;
		AutoFix[] fixes;

		if (isEnumKeyword && !startsList && isStaticallyInitializable(vd._init.isArrayInitializer))
		{
			// a D array can not be a static member with C++ linkage
			const storage = hasForeignLinkage ? "extern (D) static immutable" : "static immutable";
			fixes = [AutoFix.replacement(fileOffset, fileOffset + 4, storage, "Replace enum with static immutable")];
		}

		string message = "This enum may lead to unnecessary allocation at run-time. Use 'static immutable "
							~ vd.ident.toString().idup() ~ " = [ ...' instead.";
		addErrorMessage(range, KEY, message, fixes);

		super.visit(vd);
	}

	/// Associative literals and calls may prevent a module-level initializer from being evaluated at compile time.
	extern (D) static bool isStaticallyInitializable(AST.ArrayInitializer initializer)
	{
		import dmd.tokens : EXP;

		if (initializer is null)
		{
			return false;
		}

		foreach (element; initializer.value[])
		{
			auto expression = element.isExpInitializer;

			if (expression !is null && expression.exp.op == EXP.call)
			{
				return false;
			}
		}

		foreach (key; initializer.index[])
		{
			if (key !is null)
			{
				return false;
			}
		}

		return true;
	}
}

unittest
{
	import dscanner.analysis.config : Check, disabledConfig, StaticAnalysisConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarningsDMD, assertAutoFix, withSingleFixesApplied;
	import std.stdio : stderr;
	import std.format : format;


	enum expectedDiagnostic2 = "This enum may lead to unnecessary allocation at run-time. Use 'static "
		~ "immutable x = [ ...' instead.";

	StaticAnalysisConfig sac = disabledConfig();
	sac.enum_array_literal_check = Check.enabled;

	assertAnalyzerWarningsDMD(q{
		enum x = [1, 2, 3]; /+
		         ^^^^^^^^^ [warn]: %s +/
	}c.format(
		expectedDiagnostic2,
	), sac);

	assertAutoFix(q{
		enum x = [1, 2, 3]; // fix
	}c, q{
		static immutable x = [1, 2, 3]; // fix
	}c, sac);

	enum expectedMessage = "This enum may lead to unnecessary allocation at run-time. Use 'static "
		~ "immutable defaults = [ ...' instead.";

	assertAnalyzerWarningsDMD(q{
		enum defaults = ["run": 0, "dirty": 1]; /+
		                ^^^^^^^^^^^^^^^^^^^^^^ [warn]: %s +/
	}c.format(
		expectedMessage,
	), sac);

	enum associativeLiteral = q{
		enum defaults = ["run": 0, "dirty": 1];
	};
	assert(withSingleFixesApplied(associativeLiteral, sac) == associativeLiteral);

	enum constructedElements = q{
		enum values = [Value(0), Value(1)];
	};
	assert(withSingleFixesApplied(constructedElements, sac) == constructedElements);

	enum wideSpacing = "enum  values = [1, 2];\n";
	assert(withSingleFixesApplied(wideSpacing, sac) == wideSpacing);

	assertAutoFix(q{
		extern (C++) class Visitor
		{
			enum names = ["first", "second"]; // fix

			extern (D) struct Options
			{
				enum sizes = [1, 2]; // fix
			}
		}
	}c, q{
		extern (C++) class Visitor
		{
			extern (D) static immutable names = ["first", "second"]; // fix

			extern (D) struct Options
			{
				static immutable sizes = [1, 2]; // fix
			}
		}
	}c, sac);

	stderr.writeln("Unittest for EnumArrayLiteralCheck passed.");
}

unittest
{
	import dscanner.analysis.config : Check, disabledConfig, StaticAnalysisConfig;
	import dscanner.analysis.helpers : withSingleFixesApplied;

	StaticAnalysisConfig sac = disabledConfig();
	sac.enum_array_literal_check = Check.enabled;

	// the fix replaces `enum` for the whole list, so it would retype names it was never offered for
	enum lists = q{
		void test()
		{
			enum first = [1], second = 2;
			enum third = [1] /* a comma, in a comment */ , fourth = [2];
		}
		enum fifth = [1], sixth = ["key": 1];
	};

	assert(withSingleFixesApplied(lists, sac) == lists);
}
