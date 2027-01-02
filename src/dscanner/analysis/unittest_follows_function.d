module dscanner.analysis.unittest_follows_function;

import dmd.dsymbol : DSYM;
import dmd.id : Id;
import dmd.tokens : TOK;
import dscanner.analysis.base;
import dscanner.analysis.source_range : balancedEnd, findToken, tokensFrom;
import dscanner.analysis.transitive_visitor : AttributedDeclaratorVisitor;
import std.algorithm.searching : canFind, findAmong, startsWith;
import std.array : Appender, appender;
import std.format : format;
import std.range.primitives : empty;
import std.string : fromStringz, strip, toLower;

private enum string MISPLACED = "This documented unittest tests `%1$s` but follows `%2$s`, "
	~ "so the docs do not show it as an example of `%1$s`; move it below `%1$s`.";

private enum string ORPHANED = "This documented unittest tests `%1$s` but follows no declaration, "
	~ "so the docs do not show it as an example of `%1$s`; move it below `%1$s`.";

/// Reports documented unittests that ddoc attaches to another declaration than the one they test.
extern (C++) final class UnittestFollowsFunctionCheck(AST) : BaseAnalyzerDmd
{
	alias visit = BaseAnalyzerDmd.visit;
	mixin AnalyzerInfo!"unittest_follows_function_check";

	enum string KEY = "dscanner.style.unittest_follows_function";

	extern (D) this(string fileName)
	{
		super(fileName);
	}

	override void visit(AST.Module mod)
	{
		auto walker = ScopeWalker!AST(source);
		walker.checkScope(mod.members, null);

		foreach (finding; walker.found.data)
		{
			addErrorMessage(finding.keyword, KEY, finding.message);
		}
	}
}

/// A misplaced unittest, located by its keyword
private struct Finding
{
	size_t[2] keyword;

	string message;
}

/// Compares the documented unittests of every scope with the declarations they follow
private struct ScopeWalker(AST)
{
	const(char)[] source;

	Appender!(Finding[]) found;

	/// How many aggregates and templates surround the current scope
	size_t nesting;

	/// Checks the unittests of a module, aggregate or template, where `aggregateName` names an aggregate
	void checkScope(AST.Dsymbols* members, string aggregateName)
	{
		auto declarations = Declarations!AST.of(members);
		const declaredNames = Declarations!AST.callableNames(declarations);
		AST.Dsymbol[] preceding;

		foreach (declaration; declarations)
		{
			if (auto unitTest = declaration.isUnitTestDeclaration())
			{
				checkUnitTest(unitTest, ScopeContext!AST(preceding, declaredNames, aggregateName));
				continue;
			}

			preceding = Declarations!AST.isDitto(declaration) ? preceding ~ declaration : [declaration];
			checkNestedScope(declaration);
		}
	}

	void checkNestedScope(AST.Dsymbol declaration)
	{
		nesting++;
		scope (exit)
			nesting--;

		if (auto aggregate = declaration.isAggregateDeclaration())
		{
			checkScope(aggregate.members, Declarations!AST.nameOf(aggregate));
			return;
		}

		if (auto templated = declaration.isTemplateDeclaration())
		{
			checkScope(templated.members, null);
		}
	}

	void checkUnitTest(AST.UnitTestDeclaration unitTest, ScopeContext!AST context)
	{
		// ddoc shows a unittest above every declaration of a module as the example of the module
		const isModuleExample = nesting == 0 && context.preceding.empty;

		if (unitTest.comment() is null || isModuleExample || context.isFollowingUnknown)
		{
			return;
		}

		const keyword = findToken(source, unitTest.loc.fileOffset, TOK.unittest_);
		const used = UnittestBody!AST(unitTest, source).usedNames(keyword.end);

		if (context.isTargetUsed(used))
		{
			return;
		}

		const others = used.findAmong(context.declaredNames);

		if (!others.length)
		{
			return;
		}

		const targets = context.targets;
		const message = targets.length ? format!MISPLACED(others[0], targets[$ - 1]) : format!ORPHANED(others[0]);
		found.put(Finding([keyword.start, keyword.end], message));
	}
}

/// What a unittest is compared with: the declarations it follows and the names its scope declares
private struct ScopeContext(AST)
{
	/// The declaration above the unittest, with those before it that share its ddoc comment
	AST.Dsymbol[] preceding;

	const string[] declaredNames;

	string aggregateName;

	string[] targets()
	{
		auto names = appender!(string[])();

		foreach (declaration; preceding)
		{
			names.put(Declarations!AST.nameOf(declaration));
		}

		return names.data;
	}

	/// Whether the unittest follows something it may test without naming it
	bool isFollowingUnknown()
	{
		const names = targets;
		const isUnnamed = names.length && !names[$ - 1].length;
		return isUnnamed || !names.findAmong(LANGUAGE_CALLED).empty;
	}

	bool isTargetUsed(const string[] used)
	{
		auto accepted = appender!(string[])();
		accepted.put(targets);

		foreach (declaration; preceding)
		{
			accepted.put(Declarations!AST.memberNames(declaration));
		}

		if (targets.canFind("this"))
		{
			accepted.put(aggregateName);
		}

		return !used.findAmong(accepted.data).empty;
	}
}

/// Members that run without their name being written
private static immutable LANGUAGE_CALLED = ["opUnary", "opBinary", "opBinaryRight", "opEquals", "opCmp",
	"opCall", "opCast", "opAssign", "opOpAssign", "opIndex", "opSlice", "opIndexUnary", "opIndexAssign",
	"opIndexOpAssign", "opSliceUnary", "opSliceAssign", "opSliceOpAssign", "opDollar", "opDispatch", "opApply",
	"opApplyReverse", "toString", "toHash"];

/// Reads the declarations of a scope
private struct Declarations(AST)
{
	/// The declarations of a scope in source order, with attribute and condition blocks opened
	static AST.Dsymbol[] of(AST.Dsymbols* members)
	{
		auto declarations = appender!(AST.Dsymbol[])();

		if (members is null)
		{
			return declarations.data;
		}

		foreach (member; (*members)[])
		{
			if (member.isImport() !is null)
			{
				continue;
			}

			if (auto attribute = member.isAttribDeclaration())
			{
				declarations.put(documented(attribute));
				continue;
			}

			declarations.put(member);
		}

		return declarations.data;
	}

	/// The declarations of a block that reach the docs: of `version (unittest)` only its unittests do
	static AST.Dsymbol[] documented(AST.AttribDeclaration attribute)
	{
		auto conditional = asConditional(attribute);

		if (conditional is null)
		{
			return of(attribute.decl);
		}

		auto first = of(conditional.decl);
		auto kept = isUnittestCondition(conditional) ? unitTestsOf(first) : first;
		return kept ~ of(conditional.elsedecl);
	}

	static AST.Dsymbol[] unitTestsOf(AST.Dsymbol[] declarations)
	{
		auto unitTests = appender!(AST.Dsymbol[])();

		foreach (declaration; declarations)
		{
			if (declaration.isUnitTestDeclaration())
			{
				unitTests.put(declaration);
			}
		}

		return unitTests.data;
	}

	static AST.ConditionalDeclaration asConditional(AST.AttribDeclaration attribute)
	{
		const isConditional = attribute.dsym == DSYM.conditionalDeclaration || attribute.isStaticIfDeclaration();

		// casting an extern (C++) class is unchecked, so the kind is tested first
		return isConditional ? cast(AST.ConditionalDeclaration) attribute : null;
	}

	/// Names of the functions, aggregates and templates among `declarations`
	static string[] callableNames(AST.Dsymbol[] declarations)
	{
		auto names = appender!(string[])();

		foreach (declaration; declarations)
		{
			const isCallable = declaration.isFuncDeclaration() || declaration.isAggregateDeclaration()
				|| declaration.isTemplateDeclaration();
			const name = nameOf(declaration);

			if (isCallable && name.length && name != "this")
			{
				names.put(name);
			}
		}

		return names.data;
	}

	/// The name ddoc shows for a declaration, or null when it has none
	static string nameOf(AST.Dsymbol declaration)
	{
		if (declaration.ident is null)
		{
			return null;
		}

		if (declaration.ident == Id.ctor)
		{
			return "this";
		}

		const name = declaration.ident.toString();
		return name.startsWith("__") ? null : name.idup;
	}

	static string[] memberNames(AST.Dsymbol declaration)
	{
		auto scoped = declaration.isScopeDsymbol();
		auto names = appender!(string[])();

		foreach (member; of(scoped ? scoped.members : null))
		{
			names.put(nameOf(member));
			names.put(memberNames(member));
		}

		return names.data;
	}

	static bool isDitto(AST.Dsymbol declaration)
	{
		const comment = declaration.comment();
		const text = comment is null ? null : comment.fromStringz;
		return text.strip.toLower == "ditto";
	}
}

/// The source of a unittest block
private struct UnittestBody(AST)
{
	AST.UnitTestDeclaration declaration;

	const(char)[] source;

	/// Identifiers of the body in order, without those that only name one of its own declarations
	string[] usedNames(size_t keywordEnd)
	{
		scope locals = new LocalNames!AST();

		if (declaration.fbody !is null)
		{
			declaration.fbody.accept(locals);
		}

		const opening = findToken(source, keywordEnd, TOK.leftCurly).start;
		const end = balancedEnd(source, opening, opening);
		auto names = appender!(string[])();
		TOK previous;

		foreach (token; tokensFrom(source, opening))
		{
			if (token.start >= end)
			{
				break;
			}

			const isMember = previous == TOK.dot;
			previous = token.value;
			const name = token.value == TOK.identifier ? source[token.start .. token.end].idup : null;

			if (name.length && (isMember || !locals.names.canFind(name)))
			{
				names.put(name);
			}
		}

		return names.data;
	}
}

/// Collects the names that a unittest body declares for itself
private extern (C++) final class LocalNames(AST) : AttributedDeclaratorVisitor
{
	alias visit = AttributedDeclaratorVisitor.visit;

	string[] names;

	extern (D) void add(Named)(Named named)
	{
		if (named is null || named.ident is null)
		{
			return;
		}

		names ~= named.ident.toString().idup;
	}

	override void visit(AST.DeclarationExp expression)
	{
		expression.declaration.accept(this);
	}

	override void visit(AST.VarDeclaration declaration)
	{
		add(declaration);
		super.visit(declaration);
	}

	override void visit(AST.FuncDeclaration declaration)
	{
		add(declaration);
		addParameters(declaration);
		super.visit(declaration);
	}

	override void visit(AST.FuncLiteralDeclaration declaration)
	{
		addParameters(declaration);
		super.visit(declaration);
	}

	extern (D) void addParameters(AST.FuncDeclaration declaration)
	{
		auto type = declaration.type ? declaration.type.isTypeFunction() : null;

		if (type is null || type.parameterList.parameters is null)
		{
			return;
		}

		foreach (parameter; (*type.parameterList.parameters)[])
		{
			add(parameter);
		}
	}

	override void visit(AST.ForeachStatement statement)
	{
		foreach (parameter; (*statement.parameters)[])
		{
			add(parameter);
		}

		super.visit(statement);
	}

	override void visit(AST.ForeachRangeStatement statement)
	{
		add(statement.param);
		super.visit(statement);
	}

	override void visit(AST.IfStatement statement)
	{
		add(statement.param);
		super.visit(statement);
	}

	override void visit(AST.TryCatchStatement statement)
	{
		foreach (handler; (*statement.catches)[])
		{
			add(handler);
		}

		super.visit(statement);
	}

	override void visit(AST.StructDeclaration declaration)
	{
		add(declaration);
		super.visit(declaration);
	}

	override void visit(AST.ClassDeclaration declaration)
	{
		add(declaration);
		super.visit(declaration);
	}

	override void visit(AST.AliasDeclaration declaration)
	{
		add(declaration);
		super.visit(declaration);
	}

	override void visit(AST.TemplateDeclaration declaration)
	{
		add(declaration);
		super.visit(declaration);
	}
}

version (unittest)
{
	import dscanner.analysis.config : Check, disabledConfig, StaticAnalysisConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;
	import std.format : format;

	private StaticAnalysisConfig followsFunction()
	{
		auto config = disabledConfig();
		config.unittest_follows_function_check = Check.enabled;
		return config;
	}

}

/// Undocumented unittests never reach the docs and are accepted anywhere
unittest
{
	assertAnalyzerWarnings(q{
		void add() {}
		void sub() {}
		unittest { add(); }
		// a plain comment
		unittest { add(); }
	}c, followsFunction());
}

/// A unittest below the function it tests is accepted, also after other unittests and imports
unittest
{
	assertAnalyzerWarnings(q{
		void sub() {}
		void add() {}
		import std.stdio;
		unittest { sub(); }
		///
		unittest { sub(); add(); }
		///
		unittest { add(); }
	}c, followsFunction());
}

/// A unittest that uses no function or type of its scope is accepted
unittest
{
	assertAnalyzerWarnings(q{
		int total;
		enum limit = 3;
		alias Number = int;
		void add() {}
		void sub() {}
		///
		unittest { Number value = limit; total = value; other(); assert("add" != "sub"); /* add */ }

		struct Counter
		{
			void reset() {}

			///
			unittest { add(); }
		}
	}c, followsFunction());
}

/// A unittest that uses a member of the aggregate above it is accepted
unittest
{
	assertAnalyzerWarnings(q{
		Counter makeCounter() { return Counter.init; }
		struct Counter { void increment() {} int value; }
		///
		unittest { auto counter = makeCounter(); counter.increment(); }

		enum Color { red, green }
		///
		unittest { with (Color) { makeCounter(); auto first = red; } }

		template Checks(T) { void verify() {} }
		///
		unittest { makeCounter(); Checks!int.verify(); }

		class Box(T) { T item; }
		///
		unittest { makeCounter(); auto box = new Box!int; }
	}c, followsFunction());
}

/// Overloads share a name and a ditto declaration belongs to the group before it
unittest
{
	assertAnalyzerWarnings(q{
		void add(int value) {}
		void add(string value) {}
		///
		unittest { add(1); }

		/// Starts
		void start() {}
		/// ditto
		void stop() {}
		/// ditto
		@safe void pause() {}
		///
		unittest { start(); add(1); }
		///
		unittest { stop(); add(1); }
	}c, followsFunction());
}

/// Local variables, parameters and nested functions that shadow a name are not uses of it
unittest
{
	assertAnalyzerWarnings(q{
		void add() {}
		void sub() {}
		///
		unittest
		{
			int add = 1, other = add;
		}
		///
		unittest
		{
			void add() {}
			add();
		}
		///
		unittest
		{
			static void run(int add) { add++; }
			auto twice = (int add) => add * 2;
			auto thrice = add => add * 3;
		}
		///
		unittest
		{
			foreach (add; [1, 2]) { add++; }
			foreach (add; 0 .. 2) { add++; }
		}
		///
		unittest
		{
			if (auto add = 1) { add++; }

			try {} catch (Exception add) { add.msg = null; }
		}
		///
		unittest
		{
			struct add {}
			add value;
		}
	}c, followsFunction());
}

/// Members that the language calls by itself and nameless declarations are not guessed about
unittest
{
	assertAnalyzerWarnings(q{
		struct Vector
		{
			static Vector zero() { return Vector.init; }

			Vector opBinary(string op)(Vector other) { return other; }
			///
			unittest { auto sum = zero() + zero(); }

			string toString() { return null; }
			///
			unittest { auto text = zero(); }

			this(int x) {}
			///
			unittest { auto value = Vector(1); auto other = zero(); }

			invariant {}
			///
			unittest { zero(); }
		}

		void add() {}
		static assert(true);
		///
		unittest { add(); }
	}c, followsFunction());
}

/// A unittest that tests a function above the one it follows is reported
unittest
{
	assertAnalyzerWarnings(q{
		void add() {}
		void sub() {}
		/// Adds
		unittest /+
		^^^^^^^^ [warn]: %s +/
		{
			add();
		}
	}c.format(MISPLACED.format("add", "sub")), followsFunction());
}

/// UFCS calls, types and templates are uses, and the first one used is named
unittest
{
	assertAnalyzerWarnings(q{
		int twice(int value) { return value; }
		struct Point {}
		T identity(T)(T value) { return value; }
		void last() {}
		///
		unittest /+
		^^^^^^^^ [warn]: %1$s +/
		{
			auto value = 1.twice;
		}
		///
		unittest /+
		^^^^^^^^ [warn]: %2$s +/
		{
			Point point;
			auto value = identity(1);
		}
		///
		unittest /+
		^^^^^^^^ [warn]: %3$s +/
		{
			auto value = identity!int(1);
			int twice = 2;
		}
		///
		unittest /+
		^^^^^^^^ [warn]: %1$s +/
		{
			int twice = 2.twice;
		}
	}c.format(MISPLACED.format("twice", "last"), MISPLACED.format("Point", "last"),
		MISPLACED.format("identity", "last")), followsFunction());
}

/// Attribute labels, attributed unittests and version blocks keep the scope
unittest
{
	assertAnalyzerWarnings(q{
		void add() {}
	public:
		void sub() {}

	@safe:
		///
		@safe unittest /+
		      ^^^^^^^^ [warn]: %1$s +/
		{
			add();
		}

		version (Posix)
		{
			void posix() {}
		}
		else
		{
			void windows() {}
		}

		/**
		 * Example
		 */
		@("named") pure unittest /+
		                ^^^^^^^^ [warn]: %2$s +/
		{
			add();
		}
	}c.format(MISPLACED.format("add", "sub"), MISPLACED.format("add", "windows")), followsFunction());
}

/// Methods, variables, constructors and ditto groups are named as the declaration followed
unittest
{
	assertAnalyzerWarnings(q{
		struct Counter
		{
			void increment() {}
			void reset() {}
			///
			unittest /+
			^^^^^^^^ [warn]: %1$s +/
			{
				Counter counter;
				counter.increment();
			}

			this(int start) {}
			///
			unittest /+
			^^^^^^^^ [warn]: %2$s +/
			{
				reset();
			}
		}

		template Suite(T)
		{
			void first() {}
			int count;
			///
			unittest /+
			^^^^^^^^ [warn]: %3$s +/
			{
				first();
			}
		}

		/// Starts
		void start() {}
		/// ditto
		void stop() {}
		///
		unittest /+
		^^^^^^^^ [warn]: %4$s +/
		{
			Counter counter;
		}
	}c.format(MISPLACED.format("increment", "reset"), MISPLACED.format("reset", "this"),
		MISPLACED.format("first", "count"), MISPLACED.format("Counter", "stop")), followsFunction());
}

/// A unittest above every declaration of a module is the example of the module
unittest
{
	assertAnalyzerWarnings(q{
		module sample;

		import std.stdio;

		///
		unittest { add(); }

		void add() {}
	}c, followsFunction());
}

/// A unittest above every member of a struct is left out of the docs
unittest
{
	assertAnalyzerWarnings(q{
		struct Counter
		{
			///
			unittest /+
			^^^^^^^^ [warn]: %1$s +/
			{
				reset();
			}

			void reset() {}
		}
	}c.format(ORPHANED.format("reset")), followsFunction());
}

/// Attribute blocks that are not conditions have no else block to read
unittest
{
	assertAnalyzerWarnings(q{
		struct Line
		{
			size_t start;
			deprecated("Use start") alias line = start;
			deprecated alias offset = start;
			align(8) int aligned;
			extern (C) int linked;
			@("named") int named;
			pragma(inline, true) void run() {}
		}
	}c, followsFunction());
}

/// Helpers declared in `version (unittest)` are left out of the docs, so they are no target and no use
unittest
{
	assertAnalyzerWarnings(q{
		void add() {}

		version (unittest)
		{
			private void helper() {}
		}

		///
		unittest { add(); }

		version (unittest) void other() {}

		///
		unittest { add(); }
	}c, followsFunction());

	assertAnalyzerWarnings(q{
		version (unittest)
		{
			void helper() {}
		}
		else
		{
			void add() {}
		}
		void sub() {}
		///
		unittest /+
		^^^^^^^^ [warn]: %s +/
		{
			helper();
			add();
		}
	}c.format(MISPLACED.format("add", "sub")), followsFunction());
}
