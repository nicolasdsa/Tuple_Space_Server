#pragma once

#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <string>
#include <unordered_map>

class TupleSpace {
 public:
  TupleSpace();

  void wr(const std::string& key, const std::string& value);
  std::string rd(const std::string& key);
  std::string in(const std::string& key);

  // Returns true when service exists, false when service does not exist.
  bool ex(const std::string& key_in, const std::string& key_out, int svc_id);

 private:
  using ServiceFn = std::function<std::string(const std::string&)>;

  std::unordered_map<std::string, std::deque<std::string>> tuples_;
  std::unordered_map<int, ServiceFn> services_;
  std::mutex mu_;
  std::condition_variable cv_;
};
