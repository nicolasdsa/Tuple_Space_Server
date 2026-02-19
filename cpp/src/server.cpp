#include "tuple_space.hpp"

#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>

#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <memory>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

namespace {

int resolve_port() {
  const char* env = std::getenv("LINDA_PORT");
  if (!env) {
    return 55001;
  }
  char* end = nullptr;
  long value = std::strtol(env, &end, 10);
  if (end == env || *end != '\0' || value < 1 || value > 65535) {
    return 55001;
  }
  return static_cast<int>(value);
}

std::string trim_crlf(const std::string& s) {
  std::string out = s;
  while (!out.empty() && (out.back() == '\n' || out.back() == '\r')) {
    out.pop_back();
  }
  return out;
}

bool recv_line(int fd, std::string* out) {
  out->clear();
  char ch = '\0';
  while (true) {
    ssize_t n = ::recv(fd, &ch, 1, 0);
    if (n == 0) {
      return false;
    }
    if (n < 0) {
      if (errno == EINTR) {
        continue;
      }
      return false;
    }
    if (ch == '\n') {
      break;
    }
    out->push_back(ch);
  }
  *out = trim_crlf(*out);
  return true;
}

bool send_all(int fd, const std::string& msg) {
  size_t total = 0;
  while (total < msg.size()) {
    ssize_t n = ::send(fd, msg.data() + total, msg.size() - total, 0);
    if (n < 0) {
      if (errno == EINTR) {
        continue;
      }
      return false;
    }
    total += static_cast<size_t>(n);
  }
  return true;
}

std::string handle_command(TupleSpace& ts, const std::string& line) {
  std::istringstream iss(line);
  std::string cmd;
  if (!(iss >> cmd)) {
    return "ERROR";
  }

  if (cmd == "WR") {
    std::string key;
    if (!(iss >> key)) {
      return "ERROR";
    }
    std::string value;
    std::getline(iss, value);
    if (!value.empty() && value.front() == ' ') {
      value.erase(0, 1);
    }
    if (value.empty()) {
      return "ERROR";
    }
    ts.wr(key, value);
    return "OK";
  }

  if (cmd == "RD") {
    std::string key;
    std::string extra;
    if (!(iss >> key) || (iss >> extra)) {
      return "ERROR";
    }
    return "OK " + ts.rd(key);
  }

  if (cmd == "IN") {
    std::string key;
    std::string extra;
    if (!(iss >> key) || (iss >> extra)) {
      return "ERROR";
    }
    return "OK " + ts.in(key);
  }

  if (cmd == "EX") {
    std::string key_in;
    std::string key_out;
    std::string svc;
    std::string extra;
    if (!(iss >> key_in >> key_out >> svc) || (iss >> extra)) {
      return "ERROR";
    }
    char* end = nullptr;
    long svc_id = std::strtol(svc.c_str(), &end, 10);
    if (end == svc.c_str() || *end != '\0' || svc_id < 0 || svc_id > INT32_MAX) {
      return "ERROR";
    }
    return ts.ex(key_in, key_out, static_cast<int>(svc_id)) ? "OK" : "NO-SERVICE";
  }

  return "ERROR";
}

void handle_client(int client_fd, std::shared_ptr<TupleSpace> ts) {
  std::string line;
  while (recv_line(client_fd, &line)) {
    std::string response;
    try {
      response = handle_command(*ts, line);
    } catch (const std::exception& e) {
      std::cerr << "internal error: " << e.what() << "\n";
      response = "ERROR";
    }
    if (!send_all(client_fd, response + "\n")) {
      break;
    }
  }
  ::close(client_fd);
}

}  // namespace

int main() {
  const int port = resolve_port();

  int server_fd = ::socket(AF_INET, SOCK_STREAM, 0);
  if (server_fd < 0) {
    std::cerr << "socket failed\n";
    return 1;
  }

  int yes = 1;
  if (::setsockopt(server_fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes)) < 0) {
    std::cerr << "setsockopt failed\n";
    ::close(server_fd);
    return 1;
  }

  sockaddr_in addr{};
  addr.sin_family = AF_INET;
  addr.sin_addr.s_addr = htonl(INADDR_ANY);
  addr.sin_port = htons(static_cast<uint16_t>(port));

  if (::bind(server_fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) < 0) {
    std::cerr << "bind failed\n";
    ::close(server_fd);
    return 1;
  }

  if (::listen(server_fd, 128) < 0) {
    std::cerr << "listen failed\n";
    ::close(server_fd);
    return 1;
  }

  auto ts = std::make_shared<TupleSpace>();

  while (true) {
    int client_fd = ::accept(server_fd, nullptr, nullptr);
    if (client_fd < 0) {
      if (errno == EINTR) {
        continue;
      }
      std::cerr << "accept failed\n";
      continue;
    }
    std::thread(handle_client, client_fd, ts).detach();
  }

  return 0;
}
