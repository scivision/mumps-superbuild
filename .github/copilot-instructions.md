---
description: when building the project code, use CMake presets
applyTo: '**/*.cmake, **/CMakeLists.txt, **/CMakePresets.json, **/*.cpp, **/*.h, **/*.c, **/*.f, **/*.f90'
---

* build and test project code: `cmake --workflow default`
* only build the project code: `cmake --workflow build`

* On Windows, suggest using WSL (Windows subsystem for Linux) to test the project code, especially with options like MUMPS_parmetis=on.

* If making CMake changes that could affect linking of shared libraries, also do `cmake --workflow shared` before final wrap up.

* On Windows with MSYS on ARM64 CPU, currently Microsoft MPI doesn't support ARM64, so testing with MPI may not be possible as mpiexec is missing. Would have to use WSL or oneAPI instead to actually run the ctest MPI tests for MUMPS_parallel=on.
