// The one Xbox release Unchained runs (TODO.md item 8), and the byte extract-xiso changes in its default.xbe.
#pragma once
#include "app/xbe_fixes.h"

namespace unchained {

// extract-xiso's media check patch, which most tools that make or rewrite a disc image apply: the jge at file offset
// 0x123921 (0x133921 in memory, after the call to XAPI's disc check) becomes a jmp. src/game/hooks.cpp passes that
// check anyway, so the retail byte is set back and the copy runs as the release (build.bat names the same byte).
inline const app::XbeByte kXisoMediaPatch{0x123921, 0xEB, 0x7D, "extract-xiso's media check patch"};

}  // namespace unchained
