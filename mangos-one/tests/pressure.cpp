#include "net/SendQueue.hpp"
#include <cassert>
int main()
{
    net::SendQueue queue;
    uint8_t data[16384]{};
    const uint8_t* span;
    size_t size;
    assert(queue.gate().writableNow(0));
    queue.append(data, sizeof(data));
    assert(!queue.gate().writableNow(16384 - 200));
    assert(queue.nextSpan(span, size) && size == 16384);
    queue.consume(199);
    assert(!queue.gate().writableNow(16384 - 200));
    queue.consume(1);
    assert(queue.gate().writableNow(16384 - 200));
    queue.consume(16184);
    queue.close();
    assert(!queue.gate().writableNow(16384));
}
