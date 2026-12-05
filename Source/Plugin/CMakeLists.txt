cmake_minimum_required(VERSION 3.21)

project(UnravelingMagic LANGUAGES CXX VERSION 1.0.0)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Caminho do CommonLibSSE-NG (alandtse/CommonLibVR, branch ng).
set(COMMONLIB_DIR "$ENV{USERPROFILE}/umdev/CommonLibSSE" CACHE PATH "CommonLibSSE-NG source")

set(ENABLE_SKYRIM_SE ON CACHE BOOL " " FORCE)
set(ENABLE_SKYRIM_AE ON CACHE BOOL " " FORCE)
set(ENABLE_SKYRIM_VR OFF CACHE BOOL " " FORCE)
set(BUILD_TESTS OFF CACHE BOOL " " FORCE)

add_subdirectory(${COMMONLIB_DIR} CommonLibSSE EXCLUDE_FROM_ALL)
get_target_property(COMMONLIB_SRC_DIR CommonLibSSE SOURCE_DIR)
include(${COMMONLIB_SRC_DIR}/cmake/CommonLibSSE.cmake)

add_commonlibsse_plugin(${PROJECT_NAME}
	AUTHOR "Unraveling Magic"
	SOURCES src/plugin.cpp src/perks.cpp src/perks_cast.cpp src/distribution.cpp
)
target_compile_features(${PROJECT_NAME} PRIVATE cxx_std_23)
target_compile_definitions(${PROJECT_NAME} PRIVATE WIN32_LEAN_AND_MEAN NOMINMAX UNICODE _UNICODE)
# so o nome do .pdb dentro da DLL (sem o caminho da maquina de quem compilou)
target_link_options(${PROJECT_NAME} PRIVATE "/PDBALTPATH:%_PDB%")
# __FILE__ e source_location sem a pasta do usuario (as mensagens de erro guardam o caminho dos fontes)
file(TO_NATIVE_PATH "$ENV{USERPROFILE}/" UM_TRIM)
foreach(t ${PROJECT_NAME} CommonLibSSE)
	target_compile_options(${t} PRIVATE "/d1trimfile:${UM_TRIM}")
endforeach()
target_precompile_headers(${PROJECT_NAME} PRIVATE include/PCH.h)
target_include_directories(${PROJECT_NAME} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/include)
