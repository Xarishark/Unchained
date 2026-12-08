// The xiso-patched copy (extract-xiso's media check patch) set back to the release's default.xbe: UndoXbeFixes with
// Unchained's fix, on made-up xbe bytes (no game files needed). Build and run from the repo root:
//   clang++ -std=c++20 -Isdk/runtime -Isrc tools/tests/xbe_fixes_test.cpp -o xbe_fixes_test && ./xbe_fixes_test
#include "common/release.h"

#include <cstdio>
#include <cstring>
#include <vector>

namespace {

int g_failed = 0;

void Check(bool ok, const char* what) {
    std::printf("%s  %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) g_failed++;
}

// a stand-in for the retail default.xbe: any bytes, with the retail byte where the patch goes
std::vector<uint8_t> Retail() {
    std::vector<uint8_t> xbe(0x200000);
    for (size_t i = 0; i < xbe.size(); i++) xbe[i] = uint8_t(i * 131 + 7);
    xbe[unchained::kXisoMediaPatch.offset] = 0x7D;
    return xbe;
}

}  // namespace

int main() {
    const std::vector<app::XbeByte> fixes{unchained::kXisoMediaPatch};
    const std::vector<uint8_t> retail = Retail();

    Check(unchained::kXisoMediaPatch.offset == 0x123921 && unchained::kXisoMediaPatch.patched == 0xEB &&
              unchained::kXisoMediaPatch.retail == 0x7D,
          "the fix is build.bat's byte: file offset 0x123921, EB in the patched copy, 7D in retail");

    std::vector<uint8_t> patched = retail;
    patched[0x123921] = 0xEB;
    const char* tool = app::UndoXbeFixes(patched, fixes);
    Check(tool && std::strstr(tool, "extract-xiso"), "a patched copy is set back, naming extract-xiso");
    Check(patched == retail, "the patched copy set back is the retail xbe, byte for byte");

    std::vector<uint8_t> untouched = retail;
    Check(!app::UndoXbeFixes(untouched, fixes) && untouched == retail, "a retail copy is left alone");

    std::vector<uint8_t> other = retail;
    other[0x123921] = 0x90;  // another release, or another patch: not this tool's byte
    Check(!app::UndoXbeFixes(other, fixes) && other[0x123921] == 0x90, "another byte at the offset is left alone");

    std::vector<uint8_t> elsewhere = retail;
    elsewhere[0x123921] = 0xEB;
    elsewhere[0x1000] ^= 0xFF;  // another release that happens to have EB there: set back, but still not retail,
    app::UndoXbeFixes(elsewhere, fixes);  // so the SHA-1 check after it refuses it as before
    Check(elsewhere != retail, "another release stays another release after the fix (the SHA-1 check refuses it)");

    std::vector<uint8_t> small(0x1000, 0xEB);
    Check(!app::UndoXbeFixes(small, fixes) && small == std::vector<uint8_t>(0x1000, 0xEB),
          "an xbe shorter than the offset is left alone");

    std::vector<uint8_t> none = patched;
    none[0x123921] = 0xEB;
    Check(!app::UndoXbeFixes(none, {}), "a game with no fixes sets nothing back");

    std::printf(g_failed ? "%d failed\n" : "all passed\n", g_failed);
    return g_failed ? 1 : 0;
}
