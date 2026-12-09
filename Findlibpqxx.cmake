# Copyright 2014-2016 Kitware, Inc.
# Modifed by S. Ghannadzadeh 2021

find_package(libpqxx CONFIG)

if(NOT libpqxx_FOUND)
  ## See if we can load use pkg-config
  find_package(PkgConfig REQUIRED)
  pkg_check_modules(libpqxx REQUIRED IMPORTED_TARGET libpqxx)

  add_library(libpqxx::pqxx ALIAS PkgConfig::libpqxx) # Use our library
endif()

