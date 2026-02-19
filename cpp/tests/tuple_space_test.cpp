#include "../src/tuple_space.hpp"

#include <cassert>
#include <chrono>
#include <future>
#include <string>
#include <thread>

int main() {
  TupleSpace ts;

  ts.wr("k", "v1");
  ts.wr("k", "v2");
  assert(ts.rd("k") == "v1");
  assert(ts.in("k") == "v1");
  assert(ts.in("k") == "v2");

  auto fut = std::async(std::launch::async, [&] { return ts.rd("block"); });
  std::this_thread::sleep_for(std::chrono::milliseconds(100));
  ts.wr("block", "ready");
  assert(fut.get() == "ready");

  ts.wr("in1", "abc");
  assert(ts.ex("in1", "out1", 1));
  assert(ts.rd("out1") == "ABC");

  ts.wr("in2", "xyz");
  assert(!ts.ex("in2", "out2", 99));

  auto missing = std::async(std::launch::async, [&] { return ts.rd("out2"); });
  std::this_thread::sleep_for(std::chrono::milliseconds(100));
  ts.wr("out2", "manual");
  assert(missing.get() == "manual");

  return 0;
}
