/// Adds two numbers
int add(int first, int second)
{
	return first + second;
}

///
unittest
{
	assert(add(1, 2) == 3);
}

/// Subtracts two numbers
int subtract(int first, int second)
{
	return first - second;
}
