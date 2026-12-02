cmake_minimum_required(VERSION 3.16)
project(native LANGUAGES C CXX)

# A Remote Play könyvtár forrása (nyílt forrású chiaki-ng alapú lib, a Pylux-forkból – csak a lib/ rész).
set(PYLUX_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../third-party/pylux" CACHE PATH "")
set(CHIAKI_ENABLE_IOS ON CACHE BOOL "" FORCE)
add_subdirectory(${PYLUX_DIR} pylux EXCLUDE_FROM_ALL)

add_library(rpbridge STATIC rpbridge.c)
target_link_libraries(rpbridge PRIVATE chiaki-lib)
