# Distributed under the OSI-approved BSD 3-Clause License.  See accompanying
# file Copyright.txt or https://cmake.org/licensing for details.

#[=======================================================================[.rst:

FindLapack
----------

Finds LAPACK libraries for C / C++ / Fortran.
Works with Netlib Lapack / LapackE, AOCL, and Intel MKL.
Intel MKL relies on having environment variable MKLROOT set, typically by sourcing
mklvars.sh beforehand.

We use this FindLapack.cmake instead of the one built into CMake, which has old code for
infrequently used Lapack libraries.

Tested on Linux, MacOS and Windows with:
* GCC / Gfortran
* Clang / Flang
* Intel (icc, ifort)
* Cray


COMPONENTS
^^^^^^^^^^

``INT64``
  64-bit integers (default 32-bit integers is what most users want and what most libraries have)

``MKL``
  Intel MKL -- sequential by default, or add TBB or MPI as well
``TBB``
  Intel MKL only: use threaded building blocks TBB

``OpenMP``
  use OpenMP if supported by library (default is sequential)

``Accelerate``
  Apple Accelerate framework (macOS only). Provides BLAS and the legacy LAPACK 3.2.1 Fortran ABI,
  which is sufficient for MUMPS. It has no GEMMT extension, so use MUMPS_gemmt=off.
  Accelerate only exposes its ILP64 entry points as ``<name>$NEWLAPACK$ILP64`` symbols, which
  plain Fortran cannot reach, so the INT64 component is not supported. See Readme_LAPACK.md

``AOCL``
  AMD LAPACK fork of Netlib LAPACK.
  Requires LAPACK AOCL
  https://www.amd.com/en/developer/aocl/dense.html#lapack

``LAPACKE``
  LapackE C / C++ interface

``ArmPL``
  Arm Performance Libraries (AArch64 Linux, macOS), BLAS and LAPACK in one library.
  Found under ``ARMPL_ROOT`` or the ``ARMPL_DIR`` environment variable Arm's scripts set.
  Add ``OpenMP`` for the threaded (``_mp``) build and ``INT64`` for ILP64.

``Netlib``
  Netlib Lapack for Fortran
``OpenBLAS``
  OpenBLAS Lapack for Fortran

``LAPACK95``
  get Lapack95 interfaces for MKL or Netlib (must also specify one of MKL, Netlib)

``STATIC``
  Library search default on non-Windows is shared then static. On Windows default search is static first.
  Specifying STATIC component searches for static libraries only.

Query Variables
^^^^^^^^^^^^^^^

``LAPACK_DETERMINE_LIBRARY_VERSION``
  Determine the version of the LAPACK library found, storing it in the variable ``LAPACK_VERSION``
  (default true)


Result Variables
^^^^^^^^^^^^^^^^

``LAPACK_FOUND``
  Lapack libraries were found
``LAPACK_<component>_FOUND``
  LAPACK <component> specified was found
``LAPACK_LIBRARIES``
  Lapack library files (including BLAS
``LAPACK_INCLUDE_DIRS``
  Lapack include directories (for C/C++)

``LAPACK_VERSION``
  The version of the LAPACK library found, if requested by ``LAPACK_DETERMINE_LIBRARY_VERSION``

References
^^^^^^^^^^

* Pkg-Config and MKL:  https://software.intel.com/en-us/articles/intel-math-kernel-library-intel-mkl-and-pkg-config-tool
* MKL for Windows: https://software.intel.com/en-us/mkl-windows-developer-guide-static-libraries-in-the-lib-intel64-win-directory
* MKL Windows directories: https://software.intel.com/en-us/mkl-windows-developer-guide-high-level-directory-structure
* MKL LAPACKE (C, C++): https://software.intel.com/en-us/mkl-linux-developer-guide-calling-lapack-blas-and-cblas-routines-from-c-c-language-environments
#]=======================================================================]

include(CheckSourceCompiles)

set(LAPACK_LIBRARIES)
set(LAPACK_INCLUDE_DIRS)
set(_lapack_link_extra)

# ===== functions ==========

function(lapack_check _result path)

get_property(enabled_langs GLOBAL PROPERTY ENABLED_LANGUAGES)
if(NOT Fortran IN_LIST enabled_langs)
  return()
endif()

# check_source_compiles caches its result, so the result variable has to be keyed on the
# candidate library. Otherwise the first candidate that fails to link -- a static library
# needing extra link libraries, say -- caches a negative result, and the test is then skipped
# for every later candidate, rejecting libraries that do work.
string(MAKE_C_IDENTIFIER "${path}${_lapack_link_extra}" _id)

set(CMAKE_REQUIRED_FLAGS)
set(CMAKE_REQUIRED_LINK_OPTIONS)
set(CMAKE_REQUIRED_INCLUDES)
# _lapack_link_extra: anything a vendor finder knows its library needs at link time but doesn't
# record itself (e.g. the OpenMP runtime for ArmPL's _mp build). Empty for the others.
set(CMAKE_REQUIRED_LIBRARIES ${path} ${_lapack_link_extra})

check_source_compiles(Fortran
"program test
use, intrinsic :: iso_fortran_env, only : rk => real32
implicit none
real(rk), external :: snrm2
print *, snrm2(1, [0._rk], 1)
end program"
LAPACK_s_FOUND_${_id}
)
if(LAPACK_s_FOUND_${_id})
  return()
endif()

check_source_compiles(Fortran
"program test
use, intrinsic :: iso_fortran_env, only : rk => real64
implicit none
real(rk), external :: dnrm2
print *, dnrm2(1, [0._rk], 1)
end program"
LAPACK_d_FOUND_${_id}
)
if(LAPACK_d_FOUND_${_id})
  return()
endif()

check_source_compiles(Fortran
"program test
use, intrinsic :: iso_fortran_env, only : rk => real32
implicit none
real(rk), external :: scnrm2
print *, scnrm2(1, [(0._rk, 0._rk)], 1)
end program"
LAPACK_c_FOUND_${_id}
)
if(LAPACK_c_FOUND_${_id})
  return()
endif()

check_source_compiles(Fortran
"program test
use, intrinsic :: iso_fortran_env, only : rk => real64
implicit none
real(rk), external :: dznrm2
print *, dznrm2(1, [(0._rk, 0._rk)], 1)
end program"
LAPACK_z_FOUND_${_id}
)
if(LAPACK_z_FOUND_${_id})
  return()
endif()

set(${_result} false PARENT_SCOPE)

endfunction()

#=======================

function(lapack_netlib)

if(LAPACK95 IN_LIST LAPACK_FIND_COMPONENTS)
  find_path(LAPACK95_INCLUDE_DIR
  NAMES f95_lapack.mod
  HINTS ${LAPACK95_ROOT} $ENV{LAPACK95_ROOT}
  PATH_SUFFIXES include
  DOC "LAPACK95 Fortran module"
  )

  find_library(LAPACK95_LIBRARY
  NAMES lapack95
  HINTS ${LAPACK95_ROOT} $ENV{LAPACK95_ROOT}
  DOC "LAPACK95 library"
  )

  if(LAPACK95_LIBRARY AND LAPACK95_INCLUDE_DIR)
    set(LAPACK_LAPACK95_FOUND true PARENT_SCOPE)
  endif()
endif()

# https://centos.pkgs.org/9-stream/centos-crb-x86_64/lapack-devel-3.9.0-8.el9.x86_64.rpm.html
set(_lapack_names lapack)
if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  list(PREPEND _lapack_names lapack64)
endif()

find_library(LAPACK_LIBRARY
NAMES ${_lapack_names}
PATH_SUFFIXES lapack lapack/lib
DOC "LAPACK library"
)

cmake_path(GET LAPACK_LIBRARY PARENT_PATH _lapack_root)
cmake_path(GET _lapack_root PARENT_PATH _lapack_root)

if(LAPACKE IN_LIST LAPACK_FIND_COMPONENTS)
  find_library(LAPACKE_LIBRARY
  NAMES lapacke
  PATH_SUFFIXES lapack lapack/lib
  HINTS ${_lapack_root}
  DOC "LAPACKE library"
  )

  # lapack/include for Homebrew
  find_path(LAPACKE_INCLUDE_DIR
  NAMES lapacke.h
  PATH_SUFFIXES lapack lapack/include
  HINTS ${_lapack_root}
  DOC "LAPACKE include directory"
  )

  if(LAPACKE_LIBRARY AND LAPACKE_INCLUDE_DIR)
    set(LAPACK_LAPACKE_FOUND true PARENT_SCOPE)
  endif()
endif()

# Netlib on Cygwin and others

# https://centos.pkgs.org/9-stream/centos-crb-x86_64/blas-devel-3.9.0-8.el9.x86_64.rpm.html

set(_blas_names blas)
if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  list(PREPEND _blas_names blas64)
endif()

find_library(BLAS_LIBRARY
NAMES ${_blas_names}
PATH_SUFFIXES lapack lapack/lib blas
DOC "BLAS library"
HINTS ${_lapack_root} ${BLAS_ROOT} $ENV{BLAS_ROOT}
VALIDATOR lapack_check
)

if(LAPACK_LIBRARY AND BLAS_LIBRARY)
  set(LAPACK_Netlib_FOUND true PARENT_SCOPE)
  if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
    set(LAPACK_INT64_FOUND true PARENT_SCOPE)
  endif()

  set(LAPACK_LIBRARIES ${LAPACKE_LIBRARY} ${LAPACK_LIBRARY} ${BLAS_LIBRARY} PARENT_SCOPE)
  set(LAPACK_INCLUDE_DIRS ${LAPACKE_INCLUDE_DIR} PARENT_SCOPE)
endif()

endfunction()

#===============================
function(lapack_openblas)

set(_names openblas)
set(_path_suff)

if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  list(PREPEND _names openblas64)
  if(OpenMP IN_LIST LAPACK_FIND_COMPONENTS)
    set(_path_suff openblas64-openmp)
  else()
    set(_path_suff openblas64-serial)
  endif()
endif()

find_library(LAPACK_LIBRARY
NAMES ${_names}
PATH_SUFFIXES ${_path_suff} openblas
DOC "OpenBLAS library"
VALIDATOR lapack_check
)

cmake_path(GET LAPACK_LIBRARY PARENT_PATH _openblas_root)
cmake_path(GET _openblas_root PARENT_PATH _openblas_root)

find_path(LAPACK_INCLUDE_DIR
NAMES openblas_config.h cblas-openblas.h
HINTS ${_openblas_root}
DOC "OpenBLAS include directory"
)

if(LAPACK_LIBRARY AND LAPACK_INCLUDE_DIR)
  set(LAPACK_OpenBLAS_FOUND true PARENT_SCOPE)
  if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
    set(LAPACK_INT64_FOUND true PARENT_SCOPE)
  endif()
  if(OpenMP IN_LIST LAPACK_FIND_COMPONENTS)
    set(LAPACK_OpenMP_FOUND true PARENT_SCOPE)
  endif()

  set(LAPACK_LIBRARIES ${LAPACK_LIBRARY} PARENT_SCOPE)
  set(LAPACK_INCLUDE_DIRS ${LAPACK_INCLUDE_DIR} PARENT_SCOPE)
endif()

endfunction()


#===============================
function(lapack_armpl)

# Arm Performance Libraries: one library carries BLAS and LAPACK, in four variants named
# armpl_{lp64,ilp64}[_mp], where _mp is the OpenMP build. The install root is what Arm's
# environment scripts and modulefiles export as ARMPL_DIR.

set(_int lp64)
if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  set(_int ilp64)
endif()

set(_names armpl_${_int})
set(_lapack_link_extra)
if(OpenMP IN_LIST LAPACK_FIND_COMPONENTS)
  set(_names armpl_${_int}_mp)
  # The _mp library doesn't record a dependency on an OpenMP runtime (Arm's own
  # armpl-*-omp.pc links it with -fopenmp), so the link check and consumers need one.
  find_package(OpenMP COMPONENTS C Fortran)
  if(TARGET OpenMP::OpenMP_Fortran)
    set(_lapack_link_extra OpenMP::OpenMP_Fortran)
  elseif(TARGET OpenMP::OpenMP_C)
    set(_lapack_link_extra OpenMP::OpenMP_C)
  else()
    message(WARNING "LAPACK_VENDOR=ArmPL;OpenMP needs an OpenMP runtime, and none was found")
    return()
  endif()
endif()

find_library(LAPACK_LIBRARY
NAMES ${_names}
NAMES_PER_DIR
HINTS ${ARMPL_ROOT} ENV ARMPL_ROOT ENV ARMPL_DIR
PATH_SUFFIXES lib
DOC "Arm Performance Libraries (BLAS + LAPACK)"
VALIDATOR lapack_check
)

cmake_path(GET LAPACK_LIBRARY PARENT_PATH _armpl_root)
cmake_path(GET _armpl_root PARENT_PATH _armpl_root)

find_path(LAPACK_INCLUDE_DIR
NAMES armpl.h
HINTS ${_armpl_root} ${ARMPL_ROOT} ENV ARMPL_ROOT ENV ARMPL_DIR
PATH_SUFFIXES include
DOC "Arm Performance Libraries include directory"
)

if(LAPACK_LIBRARY AND LAPACK_INCLUDE_DIR)
  set(LAPACK_ArmPL_FOUND true PARENT_SCOPE)
  if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
    set(LAPACK_INT64_FOUND true PARENT_SCOPE)
  endif()
  if(OpenMP IN_LIST LAPACK_FIND_COMPONENTS)
    set(LAPACK_OpenMP_FOUND true PARENT_SCOPE)
  endif()

  set(LAPACK_LIBRARIES ${LAPACK_LIBRARY} ${_lapack_link_extra} PARENT_SCOPE)
  set(LAPACK_INCLUDE_DIRS ${LAPACK_INCLUDE_DIR} PARENT_SCOPE)
  set(_lapack_link_extra ${_lapack_link_extra} PARENT_SCOPE)
endif()

endfunction()


#===============================
function(lapack_accelerate)

if(NOT APPLE)
  message(WARNING "LAPACK_VENDOR=Accelerate is only available on macOS")
  return()
endif()

# There is no threading option to select here. Accelerate's BLAS threading is a runtime setting
# (BLASSetThreading(), macOS >= 15) that already defaults to "Accelerate decides", which on Apple
# silicon currently means one thread. MUMPS_openmp is what provides shared-memory parallelism with
# Accelerate. See Readme_LAPACK.md, which also notes that BLASSetThreading is thread-local.

if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  message(WARNING "Accelerate does not expose an ILP64 Fortran ABI. See Readme_LAPACK.md")
  return()
endif()

set(CMAKE_FIND_FRAMEWORK ONLY)

find_library(LAPACK_LIBRARY_Accelerate
NAMES Accelerate
DOC "Apple Accelerate framework (BLAS + LAPACK)"
)

if(LAPACK_LIBRARY_Accelerate)
  set(LAPACK_Accelerate_FOUND true PARENT_SCOPE)
  set(LAPACK_LIBRARY "$<LINK_LIBRARY:FRAMEWORK,Accelerate>")
  set(LAPACK_LIBRARY ${LAPACK_LIBRARY} PARENT_SCOPE)
  set(LAPACK_LIBRARIES ${LAPACK_LIBRARY} PARENT_SCOPE)
endif()

endfunction()


function(lapack_aocl)

set(_nodef_lapack)
if(DEFINED LAPACK_ROOT)
  set(_nodef_lapack NO_DEFAULT_PATH)
endif()

set(_names flame)
if(WIN32)
  list(APPEND _names AOCL-LibFlame-Win-MT AOCL-LibFlame-Win)

  if(NOT STATIC IN_LIST LAPACK_FIND_COMPONENTS)
    list(APPEND _names AOCL-LibFlame-Win-MT-dll AOCL-LibFlame-Win-dll)
  endif()
endif()

set(_s "LP64")
if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  string(PREPEND _s "I")
endif()

find_library(LAPACK_LIBRARY
NAMES ${_names}
NAMES_PER_DIR
PATH_SUFFIXES lib/${_s}
HINTS ${LAPACK_ROOT} $ENV{LAPACK_ROOT}
DOC "AOCL Flame library"
${_nodef_lapack}
)

cmake_path(GET LAPACK_LIBRARY PARENT_PATH _lapack_root)
cmake_path(GET _lapack_root PARENT_PATH _lapack_root)
cmake_path(GET _lapack_root PARENT_PATH _lapack_root)
cmake_path(GET _lapack_root PARENT_PATH _aocl_root)

find_path(LAPACK_INCLUDE_DIR
NAMES FLAME.h
PATH_SUFFIXES include/${_s}
HINTS ${_lapack_root}
DOC "AOCL Flame header"
${_nodef_lapack}
)

# --- BLIS

set(_names blis-mt blis)
if(WIN32)
  list(APPEND _names AOCL-LibBlis-Win-MT AOCL-LibBlis-Win)

  if(NOT STATIC IN_LIST LAPACK_FIND_COMPONENTS)
    list(APPEND _names AOCL-LibBlis-Win-MT-dll AOCL-LibBlis-Win-dll)
  endif()
endif()

find_library(BLAS_LIBRARY
NAMES ${_names}
NAMES_PER_DIR
PATH_SUFFIXES lib/${_s}
HINTS ${_aocl_root}/amd-blis ${BLAS_ROOT} $ENV{BLAS_ROOT}
VALIDATOR lapack_check
DOC "AOCL Blis library"
${_nodef_lapack}
)

find_path(BLAS_INCLUDE_DIR
NAMES blis.h
PATH_SUFFIXES include/${_s}
HINTS ${_aocl_root}/amd-blis ${BLAS_ROOT} $ENV{BLAS_ROOT}
DOC "Blis header"
${_nodef_lapack}
)

if(LAPACKE IN_LIST LAPACK_FIND_COMPONENTS)

  find_library(LAPACKE_LIBRARY
  NAMES lapacke
  PATH_SUFFIXES lib/${_s}
  HINTS ${_lapack_root} ${_aocl_root}/amd-libflame
  DOC "AOCL LAPACKE library"
  ${_nodef_lapack}
  )

  # lapack/include for Homebrew
  find_path(LAPACKE_INCLUDE_DIR
  NAMES lapacke.h
  PATH_SUFFIXES include/${_s}
  HINTS ${_lapack_root} ${_aocl_root}/amd-libflame
  DOC "AOCL LAPACKE include directory"
  ${_nodef_lapack}
  )

  if(LAPACKE_LIBRARY AND LAPACKE_INCLUDE_DIR)
    set(LAPACK_LAPACKE_FOUND true PARENT_SCOPE)
  endif()
endif()

if(LAPACK_LIBRARY AND LAPACK_INCLUDE_DIR AND BLAS_LIBRARY AND BLAS_INCLUDE_DIR)
  set(LAPACK_AOCL_FOUND true PARENT_SCOPE)
  set(LAPACK_LIBRARIES ${LAPACKE_LIBRARY} ${LAPACK_LIBRARY} ${BLAS_LIBRARY} PARENT_SCOPE)
  set(LAPACK_INCLUDE_DIRS ${LAPACKE_INCLUDE_DIR} ${LAPACK_INCLUDE_DIR} ${BLAS_INCLUDE_DIR} PARENT_SCOPE)
endif()

endfunction()

#===============================

macro(lapack_mkl)
# https://www.intel.com/content/www/us/en/docs/onemkl/developer-guide-linux/2025-0/cmake-config-for-onemkl.html

set(MKL_INTERFACE "lp64")
if(INT64 IN_LIST LAPACK_FIND_COMPONENTS)
  string(PREPEND MKL_INTERFACE "i")
endif()

if(LAPACK95 IN_LIST LAPACK_FIND_COMPONENTS)
  set(ENABLE_BLAS95 true)
  set(ENABLE_LAPACK95 true)
endif()

# MKL_THREADING default: "intel_thread" which is Intel OpenMP
# some systems have messed up OpenMP, so sequential unless requested
if(NOT DEFINED MKL_THREADING)
  if(TBB IN_LIST LAPACK_FIND_COMPONENTS)
    set(MKL_THREADING "tbb_thread")
  elseif(OpenMP IN_LIST LAPACK_FIND_COMPONENTS)
    set(MKL_THREADING "intel_thread")
  else()
    set(MKL_THREADING "sequential")
  endif()
endif()

# default: dynamic
if(STATIC IN_LIST LAPACK_FIND_COMPONENTS)
  set(MKL_LINK "static")
endif()

find_package(MKL CONFIG)

if(MKL_FOUND)
  set(LAPACK_COMPILE_OPTIONS $<TARGET_PROPERTY:MKL::MKL,INTERFACE_COMPILE_OPTIONS>)
  set(LAPACK_INCLUDE_DIR $<TARGET_PROPERTY:MKL::MKL,INTERFACE_INCLUDE_DIRECTORIES>)
  set(LAPACK_LIBRARY $<LINK_ONLY:MKL::MKL>)
  set(LAPACK_MKL_FOUND true)

  foreach(c IN ITEMS TBB LAPACK95 INT64 OpenMP)
    if(${c} IN_LIST LAPACK_FIND_COMPONENTS)
      set(LAPACK_${c}_FOUND true)
    endif()
  endforeach()

  set(LAPACK_LIBRARIES ${LAPACK_LIBRARY})
  set(LAPACK_INCLUDE_DIRS ${LAPACK_INCLUDE_DIR})
endif()

endmacro()

# ========== main program

if(NOT DEFINED LAPACK_CRAY AND DEFINED ENV{CRAYPE_VERSION})
  set(LAPACK_CRAY true)
endif()

if(NOT DEFINED LAPACK_DETERMINE_LIBRARY_VERSION)
  set(LAPACK_DETERMINE_LIBRARY_VERSION true)
endif()

if(STATIC IN_LIST LAPACK_FIND_COMPONENTS)
  set(_orig_suff ${CMAKE_FIND_LIBRARY_SUFFIXES})
  set(CMAKE_FIND_LIBRARY_SUFFIXES ${CMAKE_STATIC_LIBRARY_SUFFIX})
endif()

if(MKL IN_LIST LAPACK_FIND_COMPONENTS)
  lapack_mkl()
elseif(Netlib IN_LIST LAPACK_FIND_COMPONENTS)
  lapack_netlib()
elseif(OpenBLAS IN_LIST LAPACK_FIND_COMPONENTS)
  lapack_openblas()
elseif(AOCL IN_LIST LAPACK_FIND_COMPONENTS)
  lapack_aocl()
elseif(ArmPL IN_LIST LAPACK_FIND_COMPONENTS)
  lapack_armpl()
elseif(Accelerate IN_LIST LAPACK_FIND_COMPONENTS)
  lapack_accelerate()
elseif(LAPACK_CRAY)
  # LAPACK is implicitly part of Cray PE LibSci, use Cray compiler wrapper.
elseif(DEFINED ENV{MKLROOT} AND IS_DIRECTORY "$ENV{MKLROOT}")
  lapack_mkl()
else()
  lapack_netlib()
endif()

if(STATIC IN_LIST LAPACK_FIND_COMPONENTS)
  if(LAPACK_LIBRARY)
    set(LAPACK_STATIC_FOUND true)
  endif()
  set(CMAKE_FIND_LIBRARY_SUFFIXES ${_orig_suff})
endif()

if(LAPACK_LIBRARY AND LAPACK_DETERMINE_LIBRARY_VERSION AND NOT DEFINED LAPACK_VERSION)
  set(_lapack_version_src
[=[PROGRAM lpv
implicit none
integer :: major, minor, patch
call ilaver( major,minor, patch )
print '(i0,".",i0,".",i0)', major,minor,patch
end program
]=])
  if(LAPACK_MKL_FOUND)
    # can't use the $<LINK_ONLY:MKL::MKL> generator expression, because try_run/try_compile see it as opaque
    set(_lapack_version_libs MKL::MKL)
  else()
    set(_lapack_version_libs ${LAPACK_LIBRARY} ${_lapack_link_extra})
  endif()

  message(CHECK_START "Determining LAPACK library version ${_lapack_version_libs}")

  try_run(_lapack_version_run _lapack_version_build
    SOURCE_FROM_VAR main.f90 _lapack_version_src
    RUN_OUTPUT_STDOUT_VARIABLE _lapack_version
    LINK_LIBRARIES ${_lapack_version_libs}
  )
  unset(_lapack_version_libs)
  if(_lapack_version_run EQUAL 0 AND _lapack_version_build)
    string(STRIP "${_lapack_version}" _lapack_version)
    message(CHECK_PASS "${_lapack_version}")
    set(LAPACK_VERSION ${_lapack_version} CACHE STRING "LAPACK library API version")
  else()
    message(CHECK_FAIL "failed")
  endif()
endif()


include(FindPackageHandleStandardArgs)

if(LAPACK_CRAY)
  set(LAPACK_links true)
  find_package_handle_standard_args(LAPACK REQUIRED_VARS LAPACK_links VERSION_VAR LAPACK_VERSION)
else()
  find_package_handle_standard_args(LAPACK HANDLE_COMPONENTS REQUIRED_VARS LAPACK_LIBRARIES VERSION_VAR LAPACK_VERSION)
endif()

if(LAPACK_FOUND)
# need if _FOUND guard as can't overwrite imported target even if bad

message(VERBOSE "Lapack libraries: ${LAPACK_LIBRARIES}
Lapack include directories: ${LAPACK_INCLUDE_DIRS}")

if(NOT TARGET LAPACK::LAPACK)
  add_library(LAPACK::LAPACK INTERFACE IMPORTED)
  set_property(TARGET LAPACK::LAPACK PROPERTY INTERFACE_COMPILE_OPTIONS "${LAPACK_COMPILE_OPTIONS}")
  set_property(TARGET LAPACK::LAPACK PROPERTY INTERFACE_LINK_LIBRARIES "${LAPACK_LIBRARIES}")
  set_property(TARGET LAPACK::LAPACK PROPERTY INTERFACE_INCLUDE_DIRECTORIES "${LAPACK_INCLUDE_DIRS}")
endif()

if(LAPACK_LAPACK95_FOUND)
  set(LAPACK95_LIBRARIES ${LAPACK95_LIBRARY})
  set(LAPACK95_INCLUDE_DIRS ${LAPACK95_INCLUDE_DIR})

  if(NOT TARGET LAPACK::LAPACK95)
    add_library(LAPACK::LAPACK95 INTERFACE IMPORTED)
    set_property(TARGET LAPACK::LAPACK95 PROPERTY INTERFACE_LINK_LIBRARIES "${LAPACK95_LIBRARY}")
    set_property(TARGET LAPACK::LAPACK95 PROPERTY INTERFACE_INCLUDE_DIRECTORIES "${LAPACK95_INCLUDE_DIR}")
  endif()
endif()

endif(LAPACK_FOUND)

mark_as_advanced(BLAS_LIBRARY LAPACK_LIBRARY LAPACK_INCLUDE_DIR
LAPACK95_LIBRARY LAPACK95_INCLUDE_DIR LAPACKE_LIBRARY LAPACKE_INCLUDE_DIR)
