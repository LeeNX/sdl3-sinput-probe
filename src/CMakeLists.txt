# sdl3probe against an installed SDL3 (CMAKE_PREFIX_PATH=<prefix>). Used by scripts/build-native.sh on macOS and
# Windows; the Linux build compiles it with cc directly (scripts/build-in-container.sh).
cmake_minimum_required(VERSION 3.16)
project(sdl3probe C)

find_package(SDL3 REQUIRED CONFIG COMPONENTS SDL3-shared)
add_executable(sdl3probe sdl3probe.c)
target_link_libraries(sdl3probe PRIVATE SDL3::SDL3-shared)
set_target_properties(sdl3probe PROPERTIES C_STANDARD 11 C_STANDARD_REQUIRED ON)
if(MSVC)
  target_compile_options(sdl3probe PRIVATE /W3)
  target_compile_definitions(sdl3probe PRIVATE _CRT_SECURE_NO_WARNINGS)
else()
  target_compile_options(sdl3probe PRIVATE -O2 -Wall -Wextra)
endif()
if(APPLE)
  # libSDL3.0.dylib's install name is @rpath/libSDL3.0.dylib.
  set_target_properties(sdl3probe PROPERTIES INSTALL_RPATH "@executable_path/../lib")
endif()
# On Windows SDL3.dll is installed to bin/, next to the exe, which is where Windows looks first.
install(TARGETS sdl3probe RUNTIME DESTINATION bin)
