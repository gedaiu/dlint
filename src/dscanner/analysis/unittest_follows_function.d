module dscanner.analysis.unittest_follows_function;

import dmd.id : Id;
import dmd.tokens : TOK;
import dscanner.analysis.base;
import dscanner.analysis.source_range : balancedEnd, findToken, tokensFrom;
import dscanner.analysis.transitive_visitor : AttributedDeclaratorVisitor;
import std.algorithm.comparison : among;
import std.algorithm.searching : canFind, find, startsWith;
import std.array : array;
import std.format : format;
import std.string : strip, toLower;

/// Reports documented unittests that ddoc attaches to another declaration than the one they test.
extern (C++) final class UnittestFollowsFunctionCheck(AST) : BaseAnalyzerDmd
{
	alias visit = BaseAnalyzerDmd.visit;
	mixin AnalyzerInfo!"unittest_follows_function_check";

	enum string KEY = "dscanner.style.unittest_follows_function";
	enum string MISPLACED = "This documented unittest tests `%1$s` but follows `%2$s`, "
		~ "so the docs show it as an example of `%2$s`; move it below `%1$s`.";
	enum string ORPHANED = "This documented unittest tests `%1$s` but follows no declaration, "
		~ "so the docs do not show it as an example of `%1$s`; move it below `%1$s`.";

	extern (D) this(string fileName)
	{
		super(fileName);
	}

	override void visit(AST.Module mod)
	{
		checkScope(mod.members, null);
	}

	/// Checks the unittests of a module, aggregate or template, where `aggregateName` names an aggregate
	private extern (D) void checkScope(AST.Dsymbols* members, string aggregateName)
	{
		auto declarations = declarationsOf(members);
		const declaredNames = callableNames(declarations);
		AST.Dsymbol[] preceding;

		foreach (declaration; declarations)
		{
			if (auto unitTest = declaration.isUnitTestDeclaration())
			{
				checkUnitTest(unitTest, ScopeContext(preceding, declaredNames, aggregateName));
				continue;
			}

			if (!isDitto(declaration))
			{
				preceding = null;
			}

			preceding ~= declaration;
			checkNestedScope(declaration);
		}
	}

	private extern (D) void checkNestedScope(AST.Dsymbol declaration)
	{
		if (auto aggregate = declaration.isAggregateDeclaration())
		{
			checkScope(aggregate.members, nameOf(aggregate));
			return;
		}

		if (auto templated = declaration.isTemplateDeclaration())
		{
			checkScope(templated.members, null);
		}
	}

	private static struct ScopeContext
	{
		AST.Dsymbol[] preceding;
		const string[] declaredNames;
		string aggregateName;
	}

	private extern (D) void checkUnitTest(AST.UnitTestDeclaration unitTest, ScopeContext context)
	{
		if (unitTest.comment() is null)
		{
			return;
		}

		string[] targets;

		foreach (declaration; context.preceding)
		{
			targets ~= nameOf(declaration);
		}

		const isUnnamed = context.preceding.length && !targets[$ - 1].length;

		if (isUnnamed || targets.canFind!isCalledByTheLanguage)
		{
			return;
		}

		const keyword = findToken(source, unitTest.loc.fileOffset, TOK.unittest_);
		const used = usedNames(unitTest, keyword.end);

		if (isTargetUsed(used, targets, context))
		{
			return;
		}

		const others = used.find!(name => context.declaredNames.canFind(name));

		if (!others.length)
		{
			return;
		}

		const message = targets.length ? format!MISPLACED(others[0], targets[$ - 1]) : format!ORPHANED(others[0]);
		addErrorMessage([keyword.start, keyword.end], KEY, message);
	}

	private extern (D) bool isTargetUsed(const string[] used, const string[] targets, ScopeContext context)
	{
		auto accepted = targets.dup;

		foreach (declaration; context.preceding)
		{
			accepted ~= memberNames(declaration);
		}

		if (targets.canFind("this"))
		{
			accepted ~= context.aggregateName;
		}

		return used.canFind!(name => accepted.canFind(name));
	}

	/// Identifiers of the unittest body in order, without those that only name one of its own declarations
	private extern (D) string[] usedNames(AST.UnitTestDeclaration unitTest, size_t keywordEnd)
	{
		scope locals = new LocalNames!AST();

		if (unitTest.fbody !is null)
		{
			unitTest.fbody.accept(locals);
		}

		const opening = findToken(source, keywordEnd, TOK.leftCurly).start;
		const end = balancedEnd(source, opening, opening);
		string[] names;
		TOK previous;

		foreach (token; tokensFrom(source, opening))
		{
			if (token.start >= end)
			{
				break;
			}

			const isMember = previous == TOK.dot;
			previous = token.value;

			if (token.value != TOK.identifier)
			{
				continue;
			}

			const name = source[token.start .. token.end].idup;

			if (isMember || !locals.names.canFind(name))
			{
				names ~= name;
			}
		}

		return names;
	}

	/// The declarations of a scope in source order, with attribute and condition blocks opened
	private extern (D) static AST.Dsymbol[] declarationsOf(AST.Dsymbols* members)
	{
		AST.Dsymbol[] declarations;

		if (members is null)
		{
			return declarations;
		}

		foreach (member; (*members)[])
		{
			if (auto attribute = member.isAttribDeclaration())
			{
				declarations ~= declarationsOf(attribute.decl) ~ declarationsOf(elseDeclarations(attribute));
				continue;
			}

			if (member.isImport() is null)
			{
				declarations ~= member;
			}
		}

		return declarations;
	}

	private extern (D) static AST.Dsymbols* elseDeclarations(AST.AttribDeclaration attribute)
	{
		auto conditional = cast(AST.ConditionalDeclaration) attribute;
		return conditional ? conditional.elsedecl : null;
	}

	/// Names of the functions, aggregates and templates among `declarations`
	private extern (D) static string[] callableNames(AST.Dsymbol[] declarations)
	{
		string[] names;

		foreach (declaration; declarations)
		{
			const isCallable = declaration.isFuncDeclaration() || declaration.isAggregateDeclaration()
				|| declaration.isTemplateDeclaration();
			const name = nameOf(declaration);

			if (isCallable && name.length && name != "this")
			{
				names ~= name;
			}
		}

		return names;
	}

	/// The name ddoc shows for a declaration, or null when it has none
	private extern (D) static string nameOf(AST.Dsymbol declaration)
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

	private extern (D) static string[] memberNames(AST.Dsymbol declaration)
	{
		AST.Dsymbols* members;

		if (auto scoped = declaration.isScopeDsymbol())
		{
			members = scoped.members;
		}

		string[] names;

		foreach (member; declarationsOf(members))
		{
			names ~= nameOf(member) ~ memberNames(member);
		}

		return names;
	}

	private extern (D) static bool isDitto(AST.Dsymbol declaration)
	{
		const comment = declaration.comment();
		return comment !is null && comment[0 .. cStringLength(comment)].strip.toLower == "ditto";
	}

	private extern (D) static size_t cStringLength(const(char)* text)
	{
		import core.stdc.string : strlen;

		return strlen(text);
	}

	private extern (D) static bool isCalledByTheLanguage(string name)
	{
		return name.among("opUnary", "opBinary", "opBinaryRight", "opEquals", "opCmp", "opCall", "opCast",
			"opAssign", "opOpAssign", "opIndex", "opSlice", "opIndexUnary", "opIndexAssign", "opIndexOpAssign",
			"opSliceUnary", "opSliceAssign", "opSliceOpAssign", "opDollar", "opDispatch", "opApply",
			"opApplyReverse", "toString", "toHash") != 0;
	}
}

/// Collects the names that a unittest body declares for itself
private extern (C++) final class LocalNames(AST) : AttributedDeclaratorVisitor
{
	alias visit = AttributedDeclaratorVisitor.visit;

	string[] names;

	private extern (D) void add(Named)(Named named)
	{
		if (named !is null && named.ident !is null)
		{
			names ~= named.ident.toString().idup;
		}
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

	private extern (D) void addParameters(AST.FuncDeclaration declaration)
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

	private enum MISPLACED = "This documented unittest tests `%1$s` but follows `%2$s`, "
		~ "so the docs show it as an example of `%2$s`; move it below `%1$s`.";

	private enum ORPHANED = "This documented unittest tests `%1$s` but follows no declaration, "
		~ "so the docs do not show it as an example of `%1$s`; move it below `%1$s`.";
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

/// A unittest above every declaration that tests a later one is reported
unittest
{
	assertAnalyzerWarnings(q{
		module sample;

		import std.stdio;

		///
		unittest /+
		^^^^^^^^ [warn]: %1$s +/
		{
			add();
		}

		struct Counter
		{
			///
			unittest /+
			^^^^^^^^ [warn]: %2$s +/
			{
				reset();
			}

			void reset() {}
		}

		void add() {}
	}c.format(ORPHANED.format("add"), ORPHANED.format("reset")), followsFunction());
}

/// A deprecated alias, which the parser stores as an empty member, is passed over
unittest
{
	assertAnalyzerWarnings(q{
		struct Line
		{
			size_t start;
			deprecated("Use start") alias line = start;
		}
	}c, followsFunction());
}
