#include "tuple_space.hpp"

#include <algorithm>

TupleSpace::TupleSpace()
    : services_({
          {1, [](const std::string& s) {
             std::string out = s;
             std::transform(out.begin(), out.end(), out.begin(),
                            [](unsigned char c) { return static_cast<char>(std::toupper(c)); });
             return out;
           }},
          {2, [](const std::string& s) {
             std::string out = s;
             std::reverse(out.begin(), out.end());
             return out;
           }},
          {3, [](const std::string& s) { return std::to_string(s.size()); }},
      }) {}

void TupleSpace::wr(const std::string& key, const std::string& value) {
  std::lock_guard<std::mutex> lk(mu_);
  tuples_[key].push_back(value);
  cv_.notify_all();
}

std::string TupleSpace::rd(const std::string& key) {
  std::unique_lock<std::mutex> lk(mu_);
  cv_.wait(lk, [&] { return !tuples_[key].empty(); });
  return tuples_[key].front();
}

std::string TupleSpace::in(const std::string& key) {
  std::unique_lock<std::mutex> lk(mu_);
  cv_.wait(lk, [&] { return !tuples_[key].empty(); });
  std::string value = tuples_[key].front();
  tuples_[key].pop_front();
  return value;
}

bool TupleSpace::ex(const std::string& key_in, const std::string& key_out, int svc_id) {
  std::unique_lock<std::mutex> lk(mu_);
  cv_.wait(lk, [&] { return !tuples_[key_in].empty(); });

  std::string value = tuples_[key_in].front();
  tuples_[key_in].pop_front();

  auto it = services_.find(svc_id);
  if (it == services_.end()) {
    return false;
  }

  std::string out = it->second(value);
  tuples_[key_out].push_back(out);
  cv_.notify_all();
  return true;
}
