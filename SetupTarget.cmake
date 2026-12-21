include(AddSanitizerSuppression)

function(sg_setup_target)
  set(options
    INTERFACE
    LIBRARY
    EXECUTABLE
    INSTALL_HEADERS
    INSTALL_BINARIES
    RECURSE_SRC_DIR
    DONT_GENERATE_DOCS
    VISIBILITY_HIDDEN
    GENERATE_EXPORT_HEADER   #Libraries only
    STATIC                   #Libraries only
    SHARED                   #Libraries only
  )
  set(multiValueArgs
    INCLUDE_INTERFACE
    INCLUDE_PUBLIC
    INCLUDE_PRIVATE
    SOURCES_INTERFACE
    SOURCES_PUBLIC
    SOURCES_PRIVATE
    LINK_INTERFACE
    LINK_PUBLIC
    LINK_PRIVATE
    COMPILE_OPTIONS_INTERFACE
    COMPILE_OPTIONS_PUBLIC
    COMPILE_OPTIONS_PRIVATE
    COMPILE_FEATURES_INTERFACE
    COMPILE_FEATURES_PUBLIC
    COMPILE_FEATURES_PRIVATE
    COMPILE_DEFINITIONS_INTERFACE
    COMPILE_DEFINITIONS_PUBLIC
    COMPILE_DEFINITIONS_PRIVATE
    LINK_OPTIONS_INTERFACE
    LINK_OPTIONS_PUBLIC
    LINK_OPTIONS_PRIVATE
    PROPERTIES
    # For EXPORTED_SYMOLBS*:
    #  - read commends in "Exported symbols" below, as this option can cause problems
    #  - it's only valid in shared libraries and ELF platforms (i.e. Linux)
    EXPORTED_SYMBOLS       # e.g. "c_api_*" "c_function"
    EXPORTED_SYMBOLS_CXX   # e.g. "sg::*" "sg::net::*".
  )
  set(oneValueArgs
    TARGET
    NAMESPACE
    NAMESPACE_TARGET
    DIRECTORY
    ASAN_SUPPRESSION_FILE  #AddressSanitizer suppression file
    TSAN_SUPPRESSION_FILE  #ThreadSanitizer suppression file
    UBSAN_SUPPRESSION_FILE #UndefinedBehaviourSanitizer suppression file
    NSAN_SUPPRESSION_FILE  #NumericalSanitizer suppression file
  )
  cmake_parse_arguments(ARG "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  ##
  ## Check for required parameters
  ##
  foreach(item TARGET NAMESPACE DIRECTORY)
    if(NOT ARG_${item})
      message(FATAL_ERROR "parameter '${item}' not set for target ${ARG_TARGET}")
    endif()
  endforeach()

  if(NOT ARG_LIBRARY AND NOT ARG_EXECUTABLE AND NOT ARG_INTERFACE)
    message("Need to either INTERFACE, LIBRARY or EXECUTABLE for target ${ARG_TARGET}")
  endif()

  if(ARG_LIBRARY AND ARG_EXECUTABLE)
    message("${ARG_TARGET} can't be both LIBRARY and EXECUTABLE")
  endif()

  ##
  ## Namespace bookkeeping
  ##
  if(NOT ARG_NAMESPACE_TARGET)
      set(ARG_NAMESPACE_TARGET ${ARG_TARGET})
  endif()

  string(TOLOWER ${ARG_TARGET} TARGET_LOWER)
  string(TOLOWER ${ARG_NAMESPACE_TARGET} NAMESPACE_TARGET_LOWER)
  string(TOLOWER ${ARG_NAMESPACE} NAMESPACE_LOWER)

  # Copy headers if other flags are set
  if(INSTALL_ALL_HEADERS
     OR INSTALL_${PROJECT_NAME}_HEADERS
     OR INSTALL_${ARG_NAMESPACE}_HEADERS
     OR INSTALL_${ARG_NAMESPACE}_${ARG_NAMESPACE_TARGET}_HEADERS
     OR INSTALL_${ARG_TARGET}_HEADERS)
     set(ARG_INSTALL_HEADERS TRUE)
   endif()

  if(INSTALL_ALL_BINARIES
     OR INSTALL_${PROJECT_NAME}_BINARIES
     OR INSTALL_${ARG_NAMESPACE}_BINARIES
     OR INSTALL_${ARG_NAMESPACE}_${ARG_NAMESPACE_TARGET}_BINARIES
     OR INSTALL_${ARG_TARGET}_BINARIES)
     set(ARG_INSTALL_BINARIES TRUE)
  endif()

  ########################################################
  ## Interface (header only)
  ########################################################

  if(ARG_INTERFACE)
    add_library(${ARG_TARGET} INTERFACE)
    add_library(${ARG_NAMESPACE}::${ARG_NAMESPACE_TARGET} ALIAS ${ARG_TARGET})
  endif()

  ########################################################
  ## Library
  ########################################################
  if(ARG_LIBRARY)
    if(ARG_STATIC)
      add_library(${ARG_TARGET} STATIC)
    elseif(ARG_SHARED)
      add_library(${ARG_TARGET} SHARED)
    else()
      add_library(${ARG_TARGET})
    endif()
    add_library(${ARG_NAMESPACE}::${ARG_NAMESPACE_TARGET} ALIAS ${ARG_TARGET})

    ##
    ## Export headers
    ##
    if(ARG_GENERATE_EXPORT_HEADER)
      # Need this for for a static library, as the automatically generated header will depend on it
      string(TOUPPER "${ARG_TARGET}_STATIC_DEFINE" STATIC_DEFINE)
      string(MAKE_C_IDENTIFIER "${STATIC_DEFINE}" STATIC_DEFINE)

      include(GenerateExportHeader)
      generate_export_header(${ARG_TARGET}
        STATIC_DEFINE ${STATIC_DEFINE}
        EXPORT_FILE_NAME "${CMAKE_BINARY_DIR}/include/${NAMESPACE_LOWER}/export/${NAMESPACE_TARGET_LOWER}.h")

      if(ARG_STATIC)
        target_compile_definitions(${ARG_TARGET} PUBLIC ${STATIC_DEFINE})
      endif()
    endif()
  endif()

  ########################################################
  ## Executable
  ########################################################
  if(ARG_EXECUTABLE)
    add_executable(${ARG_TARGET})
    add_executable(${ARG_NAMESPACE}::${ARG_NAMESPACE_TARGET} ALIAS ${ARG_TARGET})
  endif()
  ########################################################

  # Record target name
  set_property(GLOBAL APPEND PROPERTY ${PROJECT_NAME}_TARGETS ${ARG_TARGET})

  ##
  ## Source files
  ##
  if(ARG_RECURSE_SRC_DIR)
    file(GLOB_RECURSE SEARCHED_SRC_FILES
      ${ARG_DIRECTORY}/src/*.c
      ${ARG_DIRECTORY}/src/*.cc
      ${ARG_DIRECTORY}/src/*.cpp)
  endif()

  if(NOT ARG_INTERFACE)
    target_sources(${ARG_TARGET}
      INTERFACE
        ${ARG_SOURCES_INTERFACE}
      PUBLIC
        ${ARG_SOURCES_PUBLIC}
      PRIVATE
        ${SEARCHED_SRC_FILES}
        ${ARG_SOURCES_PRIVATE})
  else()
    target_sources(${ARG_TARGET}
      INTERFACE
        ${ARG_SOURCES_INTERFACE}
        ${SEARCHED_SRC_FILES})
  endif()

  ##
  ## Headers
  ##
  If(ARG_INTERFACE)
    target_include_directories(${ARG_TARGET}
      INTERFACE
        ${ARG_INCLUDE_INTERFACE}
        $<INSTALL_INTERFACE:include>
        $<BUILD_INTERFACE:${ARG_DIRECTORY}/include>     # Normal heades
        $<BUILD_INTERFACE:${CMAKE_BINARY_DIR}/include>  #  generate_export_header() files
      )
  else()
    target_include_directories(${ARG_TARGET}
      INTERFACE
        ${ARG_INCLUDE_INTERFACE}
      PUBLIC
        ${ARG_INCLUDE_PUBLIC}
        $<INSTALL_INTERFACE:include>
        $<BUILD_INTERFACE:${ARG_DIRECTORY}/include>     # Normal heades
        $<BUILD_INTERFACE:${CMAKE_BINARY_DIR}/include>  #  generate_export_header() files
      PRIVATE
        ${ARG_INCLUDE_PRIVATE})
  endif()


  ##
  ## Add link libraries and compiler flags
  ##
  if(ARG_INTERFACE)
    target_link_libraries(${ARG_TARGET}
      INTERFACE
        ${ARG_LINK_INTERFACE}
        # Need to link against the file-system library in:  5<= gcc <9.1, 5<=clang<9
        $<$<AND:$<CXX_COMPILER_ID:GNU>,$<VERSION_GREATER_EQUAL:$<CXX_COMPILER_VERSION>,5>,$<VERSION_LESS:$<CXX_COMPILER_VERSION>,9.1>>:${STANDARD_LIBRARY}fs>
        $<$<AND:$<CXX_COMPILER_ID:Clang>,$<VERSION_GREATER_EQUAL:$<CXX_COMPILER_VERSION>,5>,$<VERSION_LESS:$<CXX_COMPILER_VERSION>,9.0>>:${STANDARD_LIBRARY}fs>)
  else()
    target_link_libraries(${ARG_TARGET}
      INTERFACE
        ${ARG_LINK_INTERFACE}
      PUBLIC
        ${ARG_LINK_PUBLIC}
        # Need to link against the file-system library in:  5<= gcc <9.1, 5<=clang<9
        $<$<AND:$<CXX_COMPILER_ID:GNU>,$<VERSION_GREATER_EQUAL:$<CXX_COMPILER_VERSION>,5>,$<VERSION_LESS:$<CXX_COMPILER_VERSION>,9.1>>:${STANDARD_LIBRARY}fs>
        $<$<AND:$<CXX_COMPILER_ID:Clang>,$<VERSION_GREATER_EQUAL:$<CXX_COMPILER_VERSION>,5>,$<VERSION_LESS:$<CXX_COMPILER_VERSION>,9.0>>:${STANDARD_LIBRARY}fs>
      PRIVATE
        ${ARG_LINK_PRIVATE})
  endif()

  ##
  ## Compiler features/options
  ##
  if(ARG_INTERFACE)
    target_compile_features(${ARG_TARGET}
      INTERFACE
        ${ARG_COMPILE_FEATURES_INTERFACE})

    target_compile_definitions(${ARG_TARGET}
      INTERFACE
        ${ARG_COMPILE_DEFINITIONS_INTERFACE})

    target_compile_options(${ARG_TARGET}
      INTERFACE
        ${ARG_COMPILE_OPTIONS_INTERFACE})
  else()
    target_compile_features(${ARG_TARGET}
      INTERFACE
        ${ARG_COMPILE_FEATURES_INTERFACE}
      PUBLIC
        ${ARG_COMPILE_FEATURES_PUBLIC}
      PRIVATE
        ${ARG_COMPILE_FEATURES_PRIVATE}
    )

    target_compile_definitions(${ARG_TARGET}
      INTERFACE
        ${ARG_COMPILE_DEFINITIONS_INTERFACE}
      PUBLIC
        ${ARG_COMPILE_DEFINITIONS_PUBLIC}
      PRIVATE
        ${ARG_COMPILE_DEFINITIONS_PRIVATE}
    )

    target_compile_options(${ARG_TARGET}
      INTERFACE
        ${ARG_COMPILE_OPTIONS_INTERFACE}
      PUBLIC
        ${ARG_COMPILE_OPTIONS_PUBLIC}
      PRIVATE
        ${ARG_COMPILE_OPTIONS_PRIVATE}

        #Warnings
        $<$<NOT:$<CXX_COMPILER_ID:MSVC>>:-Wall -Wextra>
        $<$<CXX_COMPILER_ID:MSVC>:/permissive->

        # Enable __cpluscplus header in MSVC for getting C++ version
        $<$<CXX_COMPILER_ID:MSVC>:/Zc:__cplusplus>)
  endif()

  ##
  ## Exported symbols
  ##
  #
  # BE CAREFUL BEFORE USING. YOU CAN CAUSE MORE PROBLEMS.
  #
  # Exports only the symbols matching the EXPORTED_SYMBOLS patterns from a shared library, through
  # a generated linker version script. Does nothing unless the target is a shared library on an ELF
  # platform.
  #
  # Sometimes VISIBILITY_HIDDEN alone is not enough. It sets -fvisibility=hidden and
  # -fvisibility-inlines-hidden, but an explicit __attribute__((visibility("default"))) in a header
  # overrides both, and third-party headers apply it freely (Boost does this through
  # BOOST_SYMBOL_VISIBLE macro).  Whatever is marked that way leaks out of the library, including
  # some inlined functions. Howeve, THIS IS NOT A PROBLEM if everyone is using the samee version of
  # the libeary that is doing this.
  #
  # Caveats, in rough order of how likely they are to bite:
  #
  #  - A version script can only take away, never add.
  #
  #  - "local: *" also hides the inline statics described above, so each module ends up with its own
  #    copy where it used to share one. That breaks anything whose identity is its address. Do not
  #    use EXPORTED_SYMBOLS on a library that passes such types across its API.
  #
  #  - "local: *" hides typeinfo and vtables too, but that does not stop an exception being caught
  #    by its exact type across the library boundary, nor dynamic_cast, AS LONG AS THE CLASS IS
  #    HEADER-ONLY.
  #
  #  - A polymorphic class whose key function (its first non-inline virtual) lives in the library
  #    is the exception to the above. Its typeinfo and vtable exist only in the library, so hiding
  #    them makes callers fail to link, with "undefined reference to typeinfo for X". Give such
  #    classes' _ZTI*/_ZTV* as patterns, or keep their virtuals inline.
  #
  #  - Windows needs nothing, as long as its exports come from __declspec(dllexport) rather than
  #    from MinGW's auto-export or CMAKE_WINDOWS_EXPORT_ALL_SYMBOLS. macOS leaks in the same way as
  #    ELF does, but wants -exported_symbols_list in a different format, which is not done here.
  #
  # Usage. Glob a whole namespace rather than naming symbols one by one: a list of names is easy to
  # get wrong, and leaving a typeinfo out of it gives the link error above.
  #
  # EXPORTED_SYMBOLS_CXX takes demangled patterns. Give one per namespace; '*' spans '::', so a
  # pattern covers nested namespaces too. Each pattern is also emitted in its typeinfo, typeinfo
  # name and vtable forms, so a class's RTTI follows it out and callers can still link.
  #
  #   EXPORTED_SYMBOLS_CXX "sg::*"           # everything in sg, sg::net included
  #   EXPORTED_SYMBOLS_CXX "sg::net::*"      # sg::net alone, the rest of sg stays in
  #
  # EXPORTED_SYMBOLS takes raw version script patterns, matched against the mangled name. Use it
  # for extern "C" functions, which have no mangled name to demangle, and for anything a demangled
  # pattern cannot reach:
  #
  #   EXPORTED_SYMBOLS "sg_c_api"
  #
  # Both may be given at once; they end up in the same script. Neither kind of pattern may contain
  # a ';', which CMake would read as a list separator, but that no longer costs anything: the
  # extern "C++" block and the ';' separators are generated here rather than written by hand.
  #
  # In a demangled pattern of your own, write '?' where a space belongs, as in
  # "sg::net::operator==?*". A pattern holding a space would have to be quoted, and quoting a
  # pattern turns globbing off, so it would then match one literal name only.
  if((ARG_EXPORTED_SYMBOLS OR ARG_EXPORTED_SYMBOLS_CXX) AND ARG_LIBRARY AND UNIX AND NOT APPLE)
    get_target_property(TARGET_TYPE ${ARG_TARGET} TYPE)
    if(TARGET_TYPE STREQUAL "SHARED_LIBRARY")
      set(GLOBAL_BLOCK "")

      # Raw patterns, matched against the mangled name
      if(ARG_EXPORTED_SYMBOLS)
        list(JOIN ARG_EXPORTED_SYMBOLS ";\n    " RAW_PATTERNS)
        string(APPEND GLOBAL_BLOCK "    ${RAW_PATTERNS};\n")
      endif()

      # Demangled patterns, in an extern "C++" block. Each is also given in its typeinfo, typeinfo
      # name and vtable forms, so that a namespace glob takes a class's RTTI out with it rather
      # than leaving callers unable to link. '?' stands in for the space: a pattern holding a space
      # would have to be quoted, and quoting a pattern turns globbing off.
      if(ARG_EXPORTED_SYMBOLS_CXX)
        set(CXX_PATTERNS "")
        foreach(pattern IN LISTS ARG_EXPORTED_SYMBOLS_CXX)
          list(APPEND CXX_PATTERNS
            "${pattern}"
            "typeinfo?for?${pattern}"
            "typeinfo?name?for?${pattern}"
            "vtable?for?${pattern}")
        endforeach()
        list(JOIN CXX_PATTERNS ";\n      " CXX_PATTERNS)
        string(APPEND GLOBAL_BLOCK "    extern \"C++\" {\n      ${CXX_PATTERNS};\n    };\n")
      endif()

      set(VERSION_SCRIPT "${CMAKE_CURRENT_BINARY_DIR}/${ARG_TARGET}.map")
      # file(CONFIGURE) only rewrites the file when it changes, so it does not force a relink
      file(CONFIGURE OUTPUT ${VERSION_SCRIPT}
        CONTENT "{\n  global:\n@GLOBAL_BLOCK@  local:\n    *;\n};\n")
      target_link_options(${ARG_TARGET} PRIVATE "LINKER:--version-script=${VERSION_SCRIPT}")
      set_property(TARGET ${ARG_TARGET} APPEND PROPERTY LINK_DEPENDS ${VERSION_SCRIPT})
    endif()
  endif()

  ##
  ## Link options
  ##
  if(ARG_INTERFACE)
    target_link_options(${ARG_TARGET}
      INTERFACE
        ${ARG_LINK_OPTIONS_INTERFACE})
  else()
    target_link_options(${ARG_TARGET}
      INTERFACE
        ${ARG_LINK_OPTIONS_INTERFACE}
      PUBLIC
        ${ARG_LINK_OPTIONS_PUBLIC}
      PRIVATE
        ${ARG_LINK_OPTIONS_PRIVATE})
   endif()

  ##
  ## Properties
  ##
  if(ARG_PROPERTIES)
    set_target_properties(${ARG_TARGET}
      PROPERTIES ${ARG_PROPERTIES})
  endif()

  ##
  ## Default symbol visibility
  ##
  if(ARG_VISIBILITY_HIDDEN)
    set_target_properties(${ARG_TARGET}
      PROPERTIES
        CXX_VISIBILITY_PRESET hidden
        C_VISIBILITY_PRESET hidden
        VISIBILITY_INLINES_HIDDEN ON)
  endif()

  ##
  ## Version
  ##
  set_target_properties(${ARG_TARGET} PROPERTIES
    VERSION ${PROJECT_VERSION}
    SOVERSION ${PROJECT_VERSION_MAJOR})

  ##
  ## Linting tools
  ##
  if(SANITIZE AND NOT ARG_INTERFACE)
    add_sanitizers(${ARG_TARGET})

    # Suppression files
    foreach(san "ASAN" "TSAN" "LSAN" "UBSAN" "NSAN")
      if(ARG_${san}_SUPPRESSION_FILE)
        add_sanitizer_suppression(${ARG_TARGET}
          SANITIZER ${san}
          SUPPRESSION_FILE ${ARG_${san}_SUPPRESSION_FILE})
      endif()
    endforeach()
  endif()

  if(USE_LINTING)
    set_target_properties(${ARG_TARGET} PROPERTIES CXX_CLANG_TIDY
      clang-tidy -p ${CMAKE_BINARY_DIR} -header-filter=. -checks=clang-analyzer-*,concurrency-*,portability-*)
    set_target_properties(${ARG_TARGET} PROPERTIES C_CLANG_TIDY
      clang-tidy -p ${CMAKE_BINARY_DIR} -header-filter=. -checks=clang-analyzer-*,concurrency-*,portability-*)
  endif()

  ##
  ## Copy dependencies
  ##

  # On DLL paltforms (e.g. Windows), copy dependent libraries to
  # executable folder. Has no effect on other systems
  #
  # Note: requires Cmake 3.26 or higher
  if (ARG_EXECUTABLE AND CMAKE_VERSION VERSION_GREATER_EQUAL "3.26.0")
    add_custom_command(TARGET ${ARG_TARGET} PRE_BUILD
      COMMAND ${CMAKE_COMMAND} -E copy -t $<TARGET_FILE_DIR:${ARG_TARGET}> $<TARGET_RUNTIME_DLLS:${ARG_TARGET}>
      COMMAND_EXPAND_LISTS)
  endif()

  ##
  ## Coverage
  ##

  if(COVERAGE AND (NOT ARG_INTERFACE))
    coverage_add_target(${ARG_TARGET})
  endif()

  ##
  ## Documentation
  ##

  if(NOT ARG_DONT_GENERATE_DOCS)
    if(BUILD_DOCS AND (ARG_LIBRARY OR ARG_INTERFACE))
      get_target_property(_SOURCES ${ARG_TARGET} SOURCES)
      get_target_property(_INTERFACE_HEADERS ${ARG_TARGET} INTERFACE_INCLUDE_DIRECTORIES)
      get_target_property(_HEADERS ${ARG_TARGET} INCLUDE_DIRECTORIES) # Headers, including private
      get_target_property(_DEFINITIONS ${ARG_TARGET} INTERFACE_COMPILE_DEFINITIONS)

      # Don't include _SOURCES, as that cause implementation to leak out (specially if using PIMPL)
      if(BUILD_DOCS_SRC)
        set_space_separated_string(DOXYGEN_INPUT ${_SOURCES} ${_INTERFACE_HEADERS})
      else()
        set_space_separated_string(DOXYGEN_INPUT ${_INTERFACE_HEADERS})
      endif()

      set_space_separated_string(DOXYGEN_INCLUDE_PATH ${_HEADERS})
      set_space_separated_string(DOXYGEN_PREDEFINED ${_DEFINITIONS})

      # Create output DIR
      set(DOXYGEN_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/docs/${NAMESPACE_LOWER}/${NAMESPACE_TARGET_LOWER})
      file(MAKE_DIRECTORY "${DOXYGEN_OUTPUT_DIRECTORY}")

      set(DOXYGEN_STRIP_FROM_PATH "${PROJECT_BINARY_DIR} ${CMAKE_BINARY_DIR} ${CMAKE_CURRENT_BINARY_DIR} ${ARG_DIRECTORY} ${CMAKE_CURRENT_LIST_DIR}")

      # set(DOXYGEN_CLANG_DATABASE_PATH ${CMAKE_BINARY_DIR})
      # set(DOXYGEN_CLANG_ASSISTED_PARSING "YES")

      set(DOXYGEN_PROJECT_NAME "${PROJECT_NAME} - ${ARG_NAMESPACE_TARGET}")

      # Generate Doxygen confile
      set(DOXYFILE_IN  ${CMAKE_BINARY_DIR}/CMakeDoxyfile.in)
      set(DOXYFILE_OUT ${CMAKE_CURRENT_BINARY_DIR}/Doxyfile)
      configure_file_with_generator_expressions(${DOXYFILE_IN} ${DOXYFILE_OUT} @ONLY)

      add_custom_target(doc_${NAMESPACE_LOWER}_${NAMESPACE_TARGET_LOWER}
        COMMAND ${DOXYGEN_EXECUTABLE} ${DOXYFILE_OUT}
        WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
        COMMENT "Generating API documentation for ${ARG_NAMESPACE}::${ARG_NAMESPACE_TARGET} ..."
        VERBATIM )

      if(NOT TARGET docs)
        add_custom_target(docs)
      endif()
      add_dependencies(docs doc_${NAMESPACE_LOWER}_${NAMESPACE_TARGET_LOWER})
    endif()
  endif()

  ##
  ## Install
  ##

  # Only look at installing headers for library/interface targets
  if(ARG_INSTALL_HEADERS AND (ARG_LIBRARY OR ARG_INTERFACE))
    install(
      DIRECTORY ${ARG_DIRECTORY}/include/
      DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}
      COMPONENT dev
      FILES_MATCHING
        PATTERN "*.h"
        PATTERN "*.hpp")

    # Note to self: look at specifying the heaeaders using TARGET_SOURCES(HEADER), file sets, etc.
    install(TARGETS ${ARG_TARGET} PUBLIC_HEADER)

    # Export heades only makes sense for libraries
    if (ARG_LIBRARY AND ARG_GENERATE_EXPORT_HEADER)
      install(
        FILES "${CMAKE_BINARY_DIR}/include/${NAMESPACE_LOWER}/export/${NAMESPACE_TARGET_LOWER}.h"
        DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}/${NAMESPACE_LOWER}/export/"
        COMPONENT dev)
    endif()
  endif()

  if(ARG_INSTALL_BINARIES)
    install(TARGETS ${ARG_TARGET}
      #EXPORT  ${PROJECT_NAME}Targets
      RUNTIME ARCHIVE FRAMEWORK LIBRARY RUNTIME FRAMEWORK BUNDLE RESOURCE)

    # Copy DLL-dependencies if a shared library or excutable on Windows on install
    if(WIN32 OR MSYS2)
      get_target_property(TARGET_TYPE ${ARG_TARGET} TYPE)
      foreach(TYPE  "EXECUTABLE" "MODULE_LIBRARY" "SHARED_LIBRARY")
        if (TARGET_TYPE STREQUAL ${TYPE})
          install(FILES $<TARGET_RUNTIME_DLLS:${ARG_TARGET}> TYPE BIN)

          # install(TARGETS ${ARG_TARGET}
          #   COMPONENT ${ARG_TARGET}
          #   RUNTIME_DEPENDENCIES
          #   PRE_EXCLUDE_REGEXES "api-ms-" "ext-ms-"
          #   POST_EXCLUDE_REGEXES ".*system32/.*\\.dll"
          #   DIRECTORIES ${CMAKE_LIBRARY_PATH})
        endif()
      endforeach()
    endif()
  endif()

endfunction()

function(setup_interface)
  sg_setup_target(INTERFACE ${ARGN})
endfunction()

function(setup_library)
  sg_setup_target(LIBRARY ${ARGN})
endfunction()

function(setup_executable)
  sg_setup_target(EXECUTABLE ${ARGN})
endfunction()
