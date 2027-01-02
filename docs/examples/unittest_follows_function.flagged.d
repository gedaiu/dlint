/// Adds two numbers
int add(int first, int second)
{
	return first + second;
}

/// Subtracts two numbers
int subtract(int first, int second)
{
	return first - second;
}

///
unittest /+
^^^^^^^^ [warn]: This documented unittest tests `add` but follows `subtract`, so the docs do not show it as an example of `add`; move it below `add`. +/
{
	assert(add(1, 2) == 3);
}
