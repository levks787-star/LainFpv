#!/usr/bin/env python
"""Build the YardFPV GDExtension and the engine-agnostic flight-model test.

Godot 4.8 API. godot-cpp 10.x is pinned to tag 10.0.1-stable (Godot 4.8).
That line no longer publishes a 4.8 branch; api_version selects the API.
"""

env = SConscript("godot-cpp/SConstruct", {"api_version": "4.8"})

# godot-cpp's env resolves relative CPPPATH entries inside godot-cpp/.
# Our sources need the repository's src/ on the include path.
lib_env = env.Clone()
lib_env.Append(CPPPATH=[Dir("#src").abspath, Dir("#src/flight").abspath])
sources = [
    File("#src/register_types.cpp"),
    File("#src/drone_body.cpp"),
    File("#src/flight/flight_model.cpp"),
    File("#src/flight/preset.cpp"),
    File("#src/flight/rates.cpp"),
]
library = lib_env.SharedLibrary(
    File("#game/bin/libyardfpv{}{}".format(env["suffix"], env["SHLIBSUFFIX"])),
    source=sources,
)
Default(library)

# `scons flight-test` builds bin/test_flight without linking Godot.
test_env = Environment()
test_env.Append(CXXFLAGS=["-std=c++17", "-O2", "-Wall", "-Wextra", "-Wno-unused-parameter", "-fno-exceptions"])
test_env.Append(CPPPATH=["src/flight"])
test_prog = test_env.Program(
    "bin/test_flight",
    [
        "src/flight/rates.cpp",
        "src/flight/preset.cpp",
        "src/flight/flight_model.cpp",
        "tests/test_flight.cpp",
    ],
)
Alias("flight-test", test_prog)
