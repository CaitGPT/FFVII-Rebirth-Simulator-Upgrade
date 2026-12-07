// The helper's loader search (src/loader_sites.hpp) on exe files, offline: loader_sites_test.exe <exe> [more exes].
// Each exe is mapped as the loader would map it (tests/image.h); nothing runs in a game. On the two builds the 1.0.x
// helper carried a table for (Steam January 2025, Epic 1.005) the answer must equal that table; on any other build the
// search must succeed and is printed. Exit code: number of failures.
#include <windows.h>

#include <cstdio>
#include <string>

#include "../src/loader_sites.hpp"
#include "image.h"

namespace
{
    // The 1.0.4 helper's tables (LoaderTlsBuilds and Loader::Builds), as RVAs, keyed by the PE link stamp.
    struct Oracle { uint32_t stamp; const char* name; uint32_t flush, slot, isLoading, vtable, global; };
    constexpr Oracle Oracles[] = {
        {0x678914BD, "steam-2025-01", 0x872a58, 0x870e42c, 0x872dec, 0x5de95e0, 0x9145d30},
        {0x6A176A26, "epic-1.005", 0x795590, 0x8640bbc, 0x7956f8, 0x5d23438, 0x907beb0},
    };
    uint32_t Stamp(const uint8_t* base)
    {
        const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
        return reinterpret_cast<const IMAGE_NT_HEADERS64*>(base + dos->e_lfanew)->FileHeader.TimeDateStamp;
    }
}

int main(int argc, char** argv)
{
    background_priority();
    namespace addr = REBIRTH_ADDR_NAMESPACE;
    int failures = 0;
    for(int i = 1; i < argc; ++i) {
        const std::wstring path(argv[i], argv[i] + std::strlen(argv[i]));
        Image img;
        if(!map_exe(path.c_str(), img)) { std::printf("FAIL %s: cannot map\n", argv[i]); ++failures; continue; }
        addr::bind_module(reinterpret_cast<uintptr_t>(img.base));
        loader_sites::Sites s;
        std::string why;
        const bool ok = loader_sites::Find(s, why);
        const uint32_t stamp = Stamp(img.base);
        const Oracle* o = nullptr;
        for(const auto& c : Oracles) if(c.stamp == stamp) o = &c;
        std::printf("%s (stamp %08X%s%s)\n", argv[i], stamp, o ? ", " : "", o ? o->name : "");
        if(!ok) { std::printf("  FAIL: %s\n", why.c_str()); ++failures; continue; }
        std::printf("  %s\n", loader_sites::Describe(s).c_str());
        if(o) {
            const auto r = [](uintptr_t a) { return addr::rva_of(a); };
            const bool same = r(s.flushLoading) == o->flush && r(s.threadSlot) == o->slot && r(s.isLoadingPackages) == o->isLoading
                && r(s.vtable) == o->vtable && r(s.global) == o->global;
            std::printf("  %s: the 1.0.4 table for %s\n", same ? "same as" : "FAIL: differs from", o->name);
            if(!same) ++failures;
        }
    }
    std::printf("%d failure(s)\n", failures);
    return failures;
}
