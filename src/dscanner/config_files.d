//          Copyright Brian Schott (Hackerpilot) 2012.
// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          http://www.boost.org/LICENSE_1_0.txt)

/// Finds, reads and converts configuration files. Editors use it to agree with the command line.
module dscanner.config_files;

import std.algorithm : canFind, startsWith;
import std.array : appender, array;
import std.exception : enforce;
import std.file : exists, readText, write;
import std.path : buildPath, dirName, extension, pathSplitter;
import std.range : empty, popBack;
import std.string : lineSplitter, strip;

import dscanner.analysis.config : defaultStaticAnalysisConfig, StaticAnalysisConfig;
import dscanner.analysis.config_yaml : iniConfigToYaml, parseYamlConfig;
import dscanner.utils : absoluteNormalizedPath;
import inifiled : readINIFile;

/// The YAML configuration names, first the one that new files get and last the ones of D-Scanner projects
private static immutable YAML_FILE_NAMES = ["dlint.yaml", "dlint.yml", "dscanner.yaml", "dscanner.yml"];
private enum INI_FILE_NAME = "dscanner.ini";
private enum IGNORE_FILE_NAME = ".dlintignore";

/// Every configuration file name, in the order they are looked for
static immutable CONFIG_FILE_NAMES = YAML_FILE_NAMES ~ INI_FILE_NAME;

version (linux) version = useXDG;
version (BSD) version = useXDG;
version (FreeBSD) version = useXDG;
version (OpenBSD) version = useXDG;
version (NetBSD) version = useXDG;
version (DragonflyBSD) version = useXDG;
version (OSX) version = useXDG;

/// Reads a YAML configuration, or a dscanner.ini when the file has another extension
StaticAnalysisConfig readConfigFile(string path)
{
	if ([".yaml", ".yml"].canFind(path.extension))
	{
		return parseYamlConfig(readText(path), path);
	}

	auto config = defaultStaticAnalysisConfig();
	readINIFile(config, path);
	return config;
}

/// Writes the dlint.yaml of the requested dscanner.ini, or of the nearest one, unless its folder has a YAML file
ConvertedConfig convertIniConfig(string requestedPath, string folder)
{
	const iniPath = requestedPath is null ? ConfigurationFolder.nearestFile(folder, [INI_FILE_NAME]) : requestedPath;
	enforce(iniPath !is null, "No " ~ INI_FILE_NAME ~ " found in " ~ folder ~ " or any of its parent folders.");
	enforce(exists(iniPath), iniPath ~ " does not exist.");

	const existing = ConfigurationFolder.firstFile(dirName(iniPath), YAML_FILE_NAMES);
	enforce(existing is null, existing ~ " already exists.");

	auto config = defaultStaticAnalysisConfig();
	readINIFile(config, iniPath);

	const yamlPath = buildPath(dirName(iniPath), YAML_FILE_NAMES[0]);
	write(yamlPath, iniConfigToYaml(config));
	return ConvertedConfig(iniPath, yamlPath);
}

/// Converting without a dscanner.ini fails and names the folder
unittest
{
	import std.exception : collectExceptionMsg;

	inFolderWith([], (folder) {
		assert(collectExceptionMsg(convertIniConfig(null, folder))
			== "No dscanner.ini found in " ~ folder ~ " or any of its parent folders.");
	});
}

/// Converting a requested dscanner.ini that is missing fails and names the file
unittest
{
	import std.exception : collectExceptionMsg;

	inFolderWith([], (folder) {
		const missing = buildPath(folder, "dscanner.ini");
		assert(collectExceptionMsg(convertIniConfig(missing, folder)) == missing ~ " does not exist.");
	});
}

/// Converting next to a dlint.yaml fails
unittest
{
	assert(conversionErrorNextTo("dlint.yaml") == buildPath(".", "dlint.yaml") ~ " already exists.");
}

/// Converting next to a dscanner.yaml, which the new file would override, fails
unittest
{
	assert(conversionErrorNextTo("dscanner.yaml") == buildPath(".", "dscanner.yaml") ~ " already exists.");
}

/// Converting a dscanner.ini of a parent folder writes the dlint.yaml next to it
unittest
{
	inFolderWith(["dscanner.ini", "source/app.d"], (folder) {
		const converted = convertIniConfig(null, buildPath(folder, "source"));
		assert(converted == ConvertedConfig(buildPath(folder, "dscanner.ini"), buildPath(folder, "dlint.yaml")));
		assert(exists(converted.yamlPath));
	});
}

/// The files of a conversion
struct ConvertedConfig
{
	/// The dscanner.ini that was read
	string iniPath;

	/// The dlint.yaml that was written
	string yamlPath;
}

/// Returns: the nearest project configuration of a folder, or the user configuration, which may not exist
string configurationLocation(string folder)
{
	const project = findProjectConfig(folder);

	if (project !is null)
	{
		return project;
	}

	const root = ConfigurationFolder.userRoot();
	const current = ConfigurationFolder.firstFile(buildPath(root, "dlint"), CONFIG_FILE_NAMES);

	if (current !is null)
	{
		return current;
	}

	const legacy = ConfigurationFolder.firstFile(buildPath(root, "dscanner"), CONFIG_FILE_NAMES);
	return legacy is null ? defaultConfigTarget(folder) : legacy;
}

version (useXDG)
{
	/// The user configuration of D-Scanner is read until there is one for dlint, and is never written
	unittest
	{
		import std.file : mkdirRecurse;
		import std.process : environment;

		const previous = environment.get("XDG_CONFIG_HOME", null);
		scope (exit) environment["XDG_CONFIG_HOME"] = previous;

		inFolderWith(["dscanner/dscanner.ini"], (folder) {
			environment["XDG_CONFIG_HOME"] = folder;
			const target = buildPath(folder, "dlint", "dlint.yaml");
			assert(configurationLocation(folder) == buildPath(folder, "dscanner", "dscanner.ini"));
			assert(defaultConfigTarget(folder) == target);

			mkdirRecurse(dirName(target));
			write(target, "");
			assert(configurationLocation(folder) == target);
		});
	}
}

/// Returns: where a default configuration is written, which is next to the project configuration if there is one
string defaultConfigTarget(string folder)
{
	const project = findProjectConfig(folder);
	const targetFolder = project is null ? buildPath(ConfigurationFolder.userRoot(), "dlint") : dirName(project);
	return buildPath(targetFolder, YAML_FILE_NAMES[0]);
}

/// Returns: the nearest configuration file in a folder or its parents, or null when there is none
string findProjectConfig(string folder)
{
	return ConfigurationFolder.nearestFile(folder, CONFIG_FILE_NAMES);
}

/// Configuration files are used in the order dlint, dscanner, ini
unittest
{
	assert(lookupOrder() == ["dlint.yaml", "dlint.yml", "dscanner.yaml", "dscanner.yml", "dscanner.ini"]);
}

/// The dscanner.ini of a folder wins over the dlint.yaml of its parent
unittest
{
	inFolderWith(["dlint.yaml", "library/dscanner.ini"], (folder) {
		assert(findProjectConfig(buildPath(folder, "library")) == buildPath(folder, "library", "dscanner.ini"));
	});
}

/// Returns: the absolute paths listed in the .dlintignore next to the project configuration of a folder
string[] ignoredPaths(string folder)
{
	const config = findProjectConfig(folder);

	if (config is null)
	{
		return null;
	}

	const root = dirName(config);
	const ignorePath = buildPath(root, IGNORE_FILE_NAME);

	if (!exists(ignorePath))
	{
		return null;
	}

	auto ignored = appender!(string[]);

	foreach (line; readText(ignorePath).lineSplitter)
	{
		const entry = line.strip;

		if (entry.empty || entry.startsWith("#"))
		{
			continue;
		}

		ignored.put(absoluteNormalizedPath(buildPath(root, entry)));
	}

	return ignored.data;
}

/// A folder without a .dlintignore ignores nothing
unittest
{
	inFolderWith(["dlint.yaml"], (folder) {
		assert(ignoredPaths(folder) == []);
	});
}

/// The .dlintignore of a parent configuration lists paths, without blank lines and comments
unittest
{
	inFolderWith(["dlint.yaml", "source/app.d"], (folder) {
		write(buildPath(folder, ".dlintignore"), "# third party\r\n\r\n  vendor/ \r\nsource/app.d\n");
		assert(ignoredPaths(buildPath(folder, "source"))
			== [buildPath(folder, "vendor"), buildPath(folder, "source", "app.d")]);
	});
}

private struct ConfigurationFolder
{
	static string nearestFile(string folder, const string[] names)
	{
		auto folders = pathSplitter(folder).array;

		while (!folders.empty)
		{
			const path = firstFile(buildPath(folders), names);

			if (path !is null)
			{
				return path;
			}

			folders.popBack();
		}

		return null;
	}

	static string firstFile(string folder, const string[] names)
	{
		foreach (name; names)
		{
			const path = buildPath(folder, name);

			if (exists(path))
			{
				return path;
			}
		}

		return null;
	}

	/// The folder that holds the configuration folder of every program
	static string userRoot()
	{
		import std.process : environment;

		version (useXDG)
		{
			const configured = environment.get("XDG_CONFIG_HOME", null);

			if (configured !is null)
			{
				return configured;
			}

			const home = environment.get("HOME", null);
			enforce(home !is null, "Both $XDG_CONFIG_HOME and $HOME are unset");
			return buildPath(home, ".config");
		}
		else version (Windows)
		{
			const appData = environment.get("APPDATA", null);
			enforce(appData !is null, "%APPDATA% is unset");
			return appData;
		}
	}
}

version (unittest)
{
	/// Runs a test in a new folder that holds the given empty files
	private void inFolderWith(const string[] files, void delegate(string folder) test)
	{
		import std.file : mkdirRecurse, rmdirRecurse, tempDir;
		import std.uuid : randomUUID;

		const folder = buildPath(tempDir, "dlint-config-" ~ randomUUID().toString());
		mkdirRecurse(folder);
		scope (exit) rmdirRecurse(folder);

		foreach (file; files)
		{
			const path = buildPath(folder, file);
			mkdirRecurse(dirName(path));
			write(path, "");
		}

		test(folder);
	}
}

version (unittest)
{
	/// The error of converting a dscanner.ini next to a file with the given name, with the folder left out
	private string conversionErrorNextTo(string name)
	{
		import std.exception : collectExceptionMsg;
		import std.string : replace;

		string message;
		inFolderWith(["dscanner.ini", name], (folder) {
			message = collectExceptionMsg(convertIniConfig(null, folder)).replace(folder, ".");
		});
		return message;
	}

	/// The names that are found when the configuration files of a folder are removed one after the other
	private string[] lookupOrder()
	{
		import std.file : remove;
		import std.path : baseName;

		string[] order;
		inFolderWith(CONFIG_FILE_NAMES, (folder) {
			order.reserve(CONFIG_FILE_NAMES.length);

			for (auto path = findProjectConfig(folder); path !is null; path = findProjectConfig(folder))
			{
				order ~= baseName(path);
				remove(path);
			}
		});
		return order;
	}
}
