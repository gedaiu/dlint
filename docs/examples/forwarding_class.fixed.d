class Queue { int first(); int last(); }

final class QueueView
{
	Queue queue;

	alias queue this;
}
