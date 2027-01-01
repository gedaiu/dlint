module dscanner.analysis.transitive_visitor;

import dmd.astcodegen : ASTCodegen;
import dmd.visitor : SemanticTimeTransitiveVisitor;

/// DMD's transitive visitor, able to walk `extern (C) int a, b;` and other attributed declarators in a function
extern (C++) abstract class AttributedDeclaratorVisitor : SemanticTimeTransitiveVisitor
{
	alias visit = SemanticTimeTransitiveVisitor.visit;

	override void visit(ASTCodegen.CompoundDeclarationStatement compound)
	{
		acceptDeclarators(compound, this);
	}
}

/// DMD's traversal of a declarator list, without its assertion that no attribute wraps a declarator
extern (D) void acceptDeclarators(CompoundDeclarationStatement, Visitor)(CompoundDeclarationStatement compound,
	Visitor visitor)
{
	foreach (statement; compound.statements[])
	{
		auto expressionStatement = statement ? statement.isExpStatement() : null;
		auto declarationExp = expressionStatement ? expressionStatement.exp.isDeclarationExp() : null;

		if (declarationExp is null)
		{
			continue;
		}

		if (auto variable = declarationExp.declaration.isVarDeclaration())
		{
			visitor.visitVarDecl(variable);
		}
		else
		{
			declarationExp.declaration.accept(visitor);
		}
	}
}

unittest
{
	import dmd.astcodegen : ASTCodegen;
	import dscanner.analysis.config : StaticAnalysisConfig, Check, disabledConfig;
	import dscanner.analysis.declare_near_use : DeclareNearUseCheck;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;
	import std.format : format;

	StaticAnalysisConfig sac = disabledConfig();
	sac.declare_near_use_check = Check.enabled;
	sac.max_declaration_distance = 0;

	assertAnalyzerWarnings(q{
		void plain()
		{
			int first, second; /+
			           ^^^^^^ [warn]: %1$s +/
			second = 1;
		}

		void linked()
		{
			extern (C) int first, second; /+
			                      ^^^^^^ [warn]: %1$s +/
			second = 1;
		}

		void annotated()
		{
			@(1) int first, second; /+
			                ^^^^^^ [warn]: %1$s +/
			second = 1;
		}

		void aligned()
		{
			align(8) int first, second; /+
			                    ^^^^^^ [warn]: %1$s +/
			second = 1;
		}
	}c.format(DeclareNearUseCheck!ASTCodegen.MESSAGE.format("second", 2, 0)), sac);
}

unittest
{
	import dscanner.analysis.config : StaticAnalysisConfig, Check, disabledConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;

	StaticAnalysisConfig sac = disabledConfig();
	sac.callee_below_caller_check = Check.enabled;

	assertAnalyzerWarnings(q{
		int helper() /+
		    ^^^^^^ [warn]: Function `helper` is declared above its first caller `test`; move it below. +/
		{
			return 1;
		}

		void test()
		{
			extern (C) int first, second = helper();
		}
	}c, sac);
}
