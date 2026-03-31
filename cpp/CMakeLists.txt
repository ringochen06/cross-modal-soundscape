cmake_minimum_required(VERSION 3.14)
project(visual_features LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(OpenCV REQUIRED)

add_executable(visual_features visual_features.cpp)
target_include_directories(visual_features PRIVATE ${OpenCV_INCLUDE_DIRS})
target_link_libraries(visual_features PRIVATE ${OpenCV_LIBS})
