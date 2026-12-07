cmake_minimum_required(VERSION 3.22)
project(SimulatorStagesHelper LANGUAGES CXX)
# The address map library (third_party/rebirth_addr, MIT), in its own namespace.
set(SS_ADDR_SOURCE third_party/rebirth_addr/rebirth_addr.cpp)
set_source_files_properties(${SS_ADDR_SOURCE} PROPERTIES COMPILE_DEFINITIONS NOMINMAX)
# The loader search on its own, with no UE4SS: -DSS_SITES_TESTS_ONLY=ON builds tests/loader_sites_test.cpp (run on
# exe files).
option(SS_SITES_TESTS_ONLY "Build only the offline loader search test" OFF)
if(SS_SITES_TESTS_ONLY)
    add_executable(loader_sites_test tests/loader_sites_test.cpp ${SS_ADDR_SOURCE})
    target_compile_features(loader_sites_test PRIVATE cxx_std_17)
    target_compile_definitions(loader_sites_test PRIVATE REBIRTH_ADDR_NAMESPACE=ss_addr NOMINMAX)
    target_include_directories(loader_sites_test PRIVATE third_party/rebirth_addr)
    return()
endif()
add_library(SimulatorStagesHelper SHARED src/main.cpp ${SS_ADDR_SOURCE})
target_compile_features(SimulatorStagesHelper PRIVATE cxx_std_23)
set_property(TARGET SimulatorStagesHelper PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")
target_compile_definitions(SimulatorStagesHelper PRIVATE UE_GAME UE_BUILD_SHIPPING PLATFORM_WINDOWS PLATFORM_MICROSOFT OVERRIDE_PLATFORM_HEADER_NAME=Windows UBT_COMPILED_PLATFORM=Win64 UNICODE _UNICODE)
file(GLOB dependency_includes LIST_DIRECTORIES true "${UE4SS_SOURCE}/deps/first/*/include")
list(FILTER dependency_includes EXCLUDE REGEX "/Unreal/include$")
target_compile_definitions(SimulatorStagesHelper PRIVATE REBIRTH_ADDR_NAMESPACE=ss_addr)
target_include_directories(SimulatorStagesHelper PRIVATE third_party/rebirth_addr
    "${UE4SS_SOURCE}/UE4SS/include" ${dependency_includes}
    "${IMGUI_SOURCE}" "${IMGUI_TEXT_EDIT_SOURCE}"
    "${UE4SS_SOURCE}/../../header-deps/zydis-v4.1.0/include"
    "${UE4SS_SOURCE}/../../header-deps/zydis-v4.1.0/dependencies/zycore/include"
    "${UEPSEUDO_SOURCE}/include" "${UEPSEUDO_SOURCE}/generated_include"
    "${UEPSEUDO_SOURCE}/include/Unreal" "${UEPSEUDO_SOURCE}/include/Unreal/Core")
target_link_libraries(SimulatorStagesHelper PRIVATE "${UE4SS_IMPORT_LIB}")
set_target_properties(SimulatorStagesHelper PROPERTIES OUTPUT_NAME main)
