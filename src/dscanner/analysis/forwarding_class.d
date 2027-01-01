module dscanner.analysis.forwarding_class;

import dscanner.analysis.base;
import dmd.astenums : STC;
import dscanner.analysis.transitive_visitor : AttributedDeclaratorVisitor;
import std.algorithm.searching : canFind;

/// Checks for final classes whose methods all forward to a single field
extern (C++) final class ForwardingClassCheck(AST) : BaseAnalyzerDmd
{
	alias visit = BaseAnalyzerDmd.visit;
	mixin AnalyzerInfo!"forwarding_class_check";

	enum string KEY = "dscanner.style.forwarding_class";
	enum string MESSAGE = "Class `%s` only forwards calls to `%s`; use the field directly or alias this.";

	extern (D) this(string fileName, TestCode testCode = TestCode.analyse)
	{
		super(fileName, testCode);
	}

	override void visit(AST.ClassDeclaration classDeclaration)
	{
		import std.algorithm.searching : canFind;
		import std.format : format;

		const collected = visitMembers(classDeclaration);

		const isFinal = (members.storageClass & STC.final_) != 0;
		const isCandidate = isFinal && !classDeclaration.isAnonymous() && collected.methodCount >= 2;

		if (isCandidate && collected.allForward && collected.fieldNames.canFind(collected.target))
		{
			addErrorMessage(nameRange(classDeclaration), KEY,
				MESSAGE.format(classDeclaration.ident.toString(), collected.target));
		}
	}

	override void visit(AST.StructDeclaration structDeclaration)
	{
		visitMembers(structDeclaration);
	}

	override void visit(AST.UnionDeclaration unionDeclaration)
	{
		visitMembers(unionDeclaration);
	}

	override void visit(AST.InterfaceDeclaration interfaceDeclaration)
	{
		visitMembers(interfaceDeclaration);
	}

	override void visit(AST.StorageClassDeclaration storageClassDeclaration)
	{
		const outerStorageClass = members.storageClass;
		members.storageClass |= storageClassDeclaration.stc;
		super.visit(storageClassDeclaration);
		members.storageClass = outerStorageClass;
	}

	override void visit(AST.TemplateDeclaration templateDeclaration)
	{
		auto member = eponymousClassOrFunction(templateDeclaration);

		if (member is null)
		{
			return super.visit(templateDeclaration);
		}

		member.accept(this);
	}

	override void visit(AST.VarDeclaration variable)
	{
		enum nonFieldStorage = STC.static_ | STC.gshared | STC.manifest;

		if (!((variable.storage_class | members.storageClass) & nonFieldStorage))
		{
			members.fieldNames ~= variable.ident.toString();
		}

		super.visit(variable);
	}

	override void visitFuncBody(AST.FuncDeclaration func)
	{
		auto outerMembers = members;
		members = Members();
		super.visitFuncBody(func);
		members = outerMembers;
	}

	override void visit(AST.FuncDeclaration func)
	{
		const isStatic = (func.storage_class | members.storageClass) & STC.static_;

		if (!isStatic)
		{
			members.addMethod(ForwardingMethod.forwardTarget(func));
		}

		visitMembers(func);
	}

	extern (D) private Members visitMembers(Node)(Node node)
	{
		auto outerMembers = members;
		members = Members();
		super.visit(node);
		auto collected = members;
		members = outerMembers;
		return collected;
	}

	Members members;

	private extern (D) static struct ForwardingMethod
	{
		static const(char)[] forwardTarget(AST.FuncDeclaration func)
		{
			auto body_ = func.fbody ? func.fbody.isCompoundStatement() : null;
			const isBlockWithOneStatement = body_ !is null && body_.statements.length == 1;
			auto statement = isBlockWithOneStatement ? body_.statements.opIndex(0) : body_ is null ? func.fbody : null;
			auto expression = statement ? statementExpression(statement) : null;
			auto call = expression ? expression.isCallExp() : null;
			auto accessed = call ? call.e1 : expression;
			auto member = accessed ? accessed.isDotIdExp() : null;
			auto templatedMember = accessed ? accessed.isDotTemplateInstanceExp() : null;
			auto receiver = member ? member.e1 : templatedMember ? templatedMember.e1 : null;
			const target = receiver ? fieldName(receiver) : null;
			const isShadowed = receiver && !isThisQualified(receiver) && parameterNames(func).canFind(target);
			const isForwarding = target !is null && !isShadowed
				&& !(call && hasSideEffect(call.arguments));
			return isForwarding ? target : null;
		}

		static string[] parameterNames(AST.FuncDeclaration func)
		{
			auto type = func.type ? func.type.isTypeFunction() : null;
			auto parameters = type ? type.parameterList.parameters : null;
			string[] names;

			names.reserve(parameters ? parameters.length : 0);

			foreach (parameter; parameters ? (*parameters)[] : null)
			{
				if (parameter.ident)
				{
					names ~= parameter.ident.toString().idup;
			}
				}

			return names;
		}

		static bool hasSideEffect(AST.Expressions* arguments)
		{
			auto finder = new SideEffectFinder!AST;

			foreach (argument; arguments ? (*arguments)[] : null)
			{
				argument.accept(finder);
			}

			return finder.found;
		}

		static const(char)[] fieldName(AST.Expression expression)
		{
			auto identifier = expression.isIdentifierExp();
			auto access = expression.isDotIdExp();
			const isThisAccess = access && access.e1.isThisExp() !is null;
			return identifier ? identifier.ident.toString()
				: isThisAccess ? access.ident.toString()
				: access ? fieldName(access.e1)
				: null;
		}

		static bool isThisQualified(AST.Expression expression)
		{
			auto access = expression.isDotIdExp();
			return access && (access.e1.isThisExp() !is null || isThisQualified(access.e1));
		}

		static AST.Expression statementExpression(AST.Statement statement)
		{
			auto returned = statement.isReturnStatement();
			auto expressionStatement = statement.isExpStatement();
			return returned ? returned.exp : expressionStatement ? expressionStatement.exp : null;
		}
	}
}

extern (C++) private final class SideEffectFinder(AST) : AttributedDeclaratorVisitor
{
	alias visit = AttributedDeclaratorVisitor.visit;

	bool found;

	override void visit(AST.AssignExp) { found = true; }

	override void visit(AST.BinAssignExp) { found = true; }

	override void visit(AST.PreExp) { found = true; }

	override void visit(AST.PostExp) { found = true; }

	override void visit(AST.CallExp) { found = true; }
}

private struct Members
{
	void addMethod(const(char)[] forwardTarget)
	{
		const isFirstMethod = methodCount == 0;
		allForward = allForward && forwardTarget !is null && (isFirstMethod || forwardTarget == target);
		target = forwardTarget;
		methodCount++;
	}

	STC storageClass;
	const(char)[][] fieldNames;
	size_t methodCount;
	bool allForward = true;
	const(char)[] target;
}

unittest
{
	import dscanner.analysis.config : StaticAnalysisConfig, Check, disabledConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;
	import std.format : format;
	import dmd.astcodegen : ASTCodegen;

	StaticAnalysisConfig sac = disabledConfig();
	sac.forwarding_class_check = Check.enabled;

	assertAnalyzerWarnings(q{
		class QueueView
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
		class Generic(T)
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
		final class Outer
		{
			class Inside
			{
				Inner inner;
				int first() { return inner.x(); }
				int second() { return inner.y(); }
			}
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		private final class Hidden /+
		                    ^^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
		final
		{
			class Grouped /+
			      ^^^^^^^ [warn]: %s +/
			{
				Inner inner;
				int first() { return inner.x(); }
				int second() { return inner.y(); }
			}
		}
		class Open
		{
			final class Nested /+
			            ^^^^^^ [warn]: %s +/
			{
				Inner inner;
				int first() { return inner.x(); }
				int second() { return inner.y(); }
			}
		}
		final:
		class Labelled /+
		      ^^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Hidden", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Grouped", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Nested", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Labelled", "inner"),
	), sac);
}

unittest
{
	import dscanner.analysis.config : StaticAnalysisConfig, Check, disabledConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;
	import std.format : format;
	import dmd.astcodegen : ASTCodegen;

	StaticAnalysisConfig sac = disabledConfig();
	sac.forwarding_class_check = Check.enabled;

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper
		{
			Inner inner;
			int first() { return inner.x(); }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		final class Notifier /+
		            ^^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			void first(int a) { inner.x(a); }
			void second() { inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Notifier", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return this.inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			@property size_t length() { return inner.length; }
			@property size_t capacity() { return inner.capacity; }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			this(Inner inner) { this.inner = inner; }
			~this() { cleanup(); }
			this(this) { copy(); }
			invariant { assert(inner !is null); }
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			static Wrapper make() { return new Wrapper; }
			static this() {}
			static ~this() {}
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
			static { void build() {} }
		}
		final class Labelled /+
		            ^^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		static:
			void build() {}
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Labelled", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Relay
		{
			int first(Inner other) { return other.x(); }
			int second(Inner other) { return other.y(); }
		}
		Inner global;
		final class Global
		{
			int first() { return global.x(); }
			int second() { return global.y(); }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		final class Wrapper /+
		            ^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			struct Point { int x; int norm() { return x * x; } }
			union Variant { int number; void reset() {} }
			interface Shape { void draw(); }
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		class Host
		{
			void run()
			{
				final class Local /+
				            ^^^^^ [warn]: %s +/
				{
					Inner inner;
					int first() { return inner.x(); }
					int second() { return inner.y(); }
				}
			}
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Local", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper(T) /+
		            ^^^^^^^ [warn]: %s +/
		{
			T inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Wrapper", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Wrapper
		{
			Inner inner;
			Other other;
			int first() { return inner.x(); }
			int second() { return other.y(); }
		}
		final class Doubled
		{
			Inner inner;
			Other other;
			int first() { return inner.x(); }
			int second() { return other.y(); }
			int third() { return inner.z(); }
		}
		final class Adder
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y() + 1; }
		}
		final class Doer
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { prepare(); return inner.y(); }
		}
		final class Caller
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return compute(inner); }
		}
		final class Invoker
		{
			Inner inner;
			int first() { return inner(1); }
			int second() { return inner(2); }
		}
		final class Chained
		{
			Inner inner;
			int first() { return inner.x().y(); }
			int second() { return inner.x().z(); }
		}
		final class Assigner
		{
			Inner inner;
			void first() { inner.x = 1; }
			void second() { inner.y = 2; }
		}
		final class Silent
		{
			Inner inner;
			void first() {}
			void second() {}
		}
		final class Logger
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { log(); }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		abstract class Shape
		{
			Inner inner;
			abstract void draw();
			abstract void erase();
		}
		interface Drawable
		{
			void draw();
			void erase();
		}
		final class Half
		{
			Inner inner;
			abstract void draw();
			void erase() { inner.erase(); }
		}
		struct Wrapper
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
		final class Aliased
		{
			Inner inner;
			alias inner this;
		}
		final class Single
		{
			Inner inner;
			int first() { return inner.x(); }
		}
		final class StaticOnly
		{
			Inner inner;
			static int first() { return inner.x(); }
			static int second() { return inner.y(); }
		}
		final class Constructed
		{
			Inner inner;
			this(Inner inner) { this.inner = inner; }
			~this() { inner.close(); }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		final class Mixed /+
		            ^^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.x(); }
			void second(int a) { inner.y(a); }
		}
		final class Deep /+
		            ^^^^ [warn]: %s +/
		{
			Inner inner;
			int first() { return inner.a.x(); }
			int second() { return this.inner.b.c.y(); }
		}
		final class Renamer /+
		            ^^^^^^^ [warn]: %s +/
		{
			Engine engine;
			void start() { engine.run(); }
			void stop() { engine.halt(); }
		}
		final class Hidden /+
		            ^^^^^^ [warn]: %s +/
		{
		private:
			Inner inner;
		protected void first() { inner.x(); }
		package int second() { return inner.y(); }
		private int third() { return inner.z(); }
		}
		final class Outer
		{
			Inner inner;
			int first() { return inner.x() + 1; }
			final class Nested /+
			            ^^^^^^ [warn]: %s +/
			{
				Inner shared_;
				int first() { return shared_.x(); }
				int second() { return shared_.y(); }
			}
		}
		final class Forwarder /+
		            ^^^^^^^^^ [warn]: %s +/
		{
			Inner inner;
			final class Busy
			{
				Inner other;
				int first() { return other.x() + 1; }
				int second() { return other.y(); }
			}
			int first() { return inner.x(); }
			int second() { return inner.y(); }
		}
	}c.format(
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Mixed", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Deep", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Renamer", "engine"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Hidden", "inner"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Nested", "shared_"),
		ForwardingClassCheck!ASTCodegen.MESSAGE.format("Forwarder", "inner"),
	), sac);

	assertAnalyzerWarnings(q{
		final class Tripled
		{
			Inner inner;
			int first() { return inner.x(); }
			int second() { return inner.y(); }
			int third() { return inner.z() * 2; }
		}
	}c, sac);
}

unittest
{
	import dscanner.analysis.config : StaticAnalysisConfig, Check, disabledConfig;
	import dscanner.analysis.helpers : assertAnalyzerWarnings = assertAnalyzerWarningsDMD;

	StaticAnalysisConfig sac = disabledConfig();
	sac.forwarding_class_check = Check.enabled;

	assertAnalyzerWarnings(q{
		final class C
		{
			int[] items;
			size_t a(int[] items) { return items.length; }
			size_t b(int[] items) { return items.length; }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		struct Sink { void send(int n) {} }
		final class C
		{
			Sink s;
			int seq;
			void next() { s.send(++seq); }
			void reset() { s.send(seq = 0); }
		}
		final class Counting
		{
			Sink s;
			int seq;
			void next() { s.send(seq++); }
			void add() { s.send(seq += 2); }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		final class C /+
		            ^ [warn]: Class `C` only forwards calls to `x`; use the field directly or alias this. +/
		{
			int[] x;
			size_t a() => x.length;
			size_t b() => x.length;
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		final class C /+
		            ^ [warn]: Class `C` only forwards calls to `s`; use the field directly or alias this. +/
		{
			S s;
			void a() { s.run!int(); }
			void b() { s.run!uint(); }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		final class C /+
		            ^ [warn]: Class `C` only forwards calls to `x`; use the field directly or alias this. +/
		{
			int[] x;
			size_t a(int x) { return this.x.length; }
			size_t b() { return x.length; }
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		int[] items;
		final class C
		{
			this() { int[] items; }
			size_t a() => items.length;
			size_t b() => items.length;
		}
	}c, sac);

	assertAnalyzerWarnings(q{
		int seq;
		int next() { return ++seq; }
		struct Sink { void send(int n) {} }
		final class C { Sink s; void a() { s.send(next()); } void b() { s.send(next()); } }
	}c, sac);

	assertAnalyzerWarnings(q{
		void f()
		{
			auto w = new class
			{
				int[] x;
				size_t a() { return x.length; }
				size_t b() { return x.length; }
			};
		}
	}c, sac);
}

unittest
{
	import dscanner.analysis.helpers : analyzerWarningCount;

	alias warningCount = analyzerWarningCount!ForwardingClassCheck;
	enum fileName = "forwarding_class_skip_tests.d";

	enum code = "unittest { final class C { int[] x; "
		~ "size_t a() { return x.length; } size_t b() { return x.length; } } }";
	assert(warningCount(fileName, code, TestCode.skip) == 0);
	assert(warningCount(fileName, code, TestCode.analyse) == 1);
}
