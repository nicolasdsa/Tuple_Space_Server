cmake_minimum_required(VERSION 3.16)
project(linda_cpp LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(tuple_space src/tuple_space.cpp)
target_include_directories(tuple_space PUBLIC src)

add_executable(linda_server src/server.cpp)
target_link_libraries(linda_server PRIVATE tuple_space pthread)

add_executable(tuple_space_test tests/tuple_space_test.cpp)
target_link_libraries(tuple_space_test PRIVATE tuple_space pthread)

enable_testing()
add_test(NAME tuple_space_test COMMAND tuple_space_test)
