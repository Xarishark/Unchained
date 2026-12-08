"""Checks metadata/game holds only what a build without the game needs: names, addresses, hooks, imports and the
xbe's SHA-1, and nothing of the game's code or data. Every line of every file must match one of a few fixed shapes
whose only values are names and at most a few numbers (addresses and offsets), so a run of code or data bytes can't
pass. Run before committing the folder, and in CI before a build.

  python3 tools/metadata/check_metadata.py [metadata/game]

Exit status 1 when anything else is found, naming the file and line.
"""
import re
import sys
from pathlib import Path

NAME = r"[A-Za-z_][A-Za-z0-9_]*"
HEX8 = r"[0-9A-F]{8}"
FUNC = r"sub_[A-Za-z0-9_]+"  # sub_<address> or sub_<name> (codegen.cpp FuncName)
HEX = r"0x[0-9A-Fa-f]{1,8}u?"

# file: the shapes its lines may have (xbe_recomp's tools/recomp/codegen_emit.cpp writes them)
SHAPES = {
    "image_symbols.h": [
        r"#pragma once",
        r'#define IMAGE_XBE "default\.xbe"',
        rf"#define SYM_{NAME} {HEX8}",
        rf"#define HAS_{NAME} [01]",
        r"#define IMAGE_NAMED 1",
        r"#define IMAGE_SYMBOLS\(X\) \\",
        rf"\tX\({NAME}\)( \\)?",
        rf"#define XDK_{NAME} {HEX}",
        r"#define IMAGE_ABI\(X\) \\",
        rf"\tX\({NAME}(, {NAME}(\([0-9]{{1,3}}\))?){{0,8}}\)( \\)?",
    ],
    "x86_recomp_shared.h": [
        r"#pragma once",
        r'#include "cpu/x86_ops\.h"',
        r"",
        rf"X86_EXTERN_FUNC\({FUNC}\);",
        rf"X86_HOST_API (bool|void) {NAME}\(X86Context& ctx, uint8_t\* base\);",
    ],
    "hook_exports.h": [
        r"#pragma once",
        rf'#pragma comment\(linker, "/EXPORT:\?{NAME}@@YA(_N|X)AEAUX86Context@@PEAE@Z"\)',
    ],
    "imports.def": [
        r"LIBRARY Unchained\.dll",
        r"EXPORTS",
        rf"    {NAME} DATA",
        rf"    __imp__{FUNC}",
        rf"    {FUNC} == __imp__{FUNC}",
    ],
    "xbe.sha1": [r"[0-9a-f]{40}"],
}
# the one release Unchained runs (TODO.md item 8)
RELEASE_SHA1 = "3ea30323cec5734ddd4d535b5a269786b6900dc4"
MAX_LINE = 200


def check(folder: Path) -> list[str]:
    problems = []
    found = sorted(p.name for p in folder.iterdir())
    for extra in sorted(set(found) - set(SHAPES)):
        problems.append(f"{extra}: not a metadata file, take it out")
    for name, shapes in SHAPES.items():
        path = folder / name
        if not path.is_file():
            problems.append(f"{name}: missing")
            continue
        data = path.read_bytes()
        if b"\0" in data or b"\r" in data:
            problems.append(f"{name}: binary bytes or CR line ends")
            continue
        try:
            text = data.decode("ascii")
        except UnicodeDecodeError:
            problems.append(f"{name}: not plain ASCII")
            continue
        patterns = [re.compile(s) for s in shapes]
        for number, line in enumerate(text.split("\n"), 1):
            if line == "" and number == len(text.split("\n")):
                continue  # the end of the last line
            if len(line) > MAX_LINE or not any(p.fullmatch(line) for p in patterns):
                problems.append(f"{name}:{number}: unexpected line: {line[:80]!r}")
                if len(problems) > 20:
                    return problems
    sha = folder / "xbe.sha1"
    if sha.is_file() and sha.read_text().strip() != RELEASE_SHA1:
        problems.append(f"xbe.sha1: {sha.read_text().strip()} is not the supported release's {RELEASE_SHA1}")
    return problems


def summary(folder: Path) -> str:
    text = {p.name: p.read_text() for p in folder.iterdir() if p.is_file()}
    syms = text.get("image_symbols.h", "")
    shared = text.get("x86_recomp_shared.h", "")
    return "\n".join([
        f"  image_symbols.h      {syms.count('#define SYM_')} named addresses, {syms.count('#define XDK_')} XDK layout offsets",
        f"  x86_recomp_shared.h  {shared.count('X86_EXTERN_FUNC(')} function declarations, {shared.count('X86_HOST_API')} hooks",
        f"  hook_exports.h       {text.get('hook_exports.h', '').count('/EXPORT:')} hook exports",
        f"  imports.def          {text.get('imports.def', '').count('__imp__') // 2} imported functions",
        f"  xbe.sha1             {text.get('xbe.sha1', '').strip()}",
    ])


def main() -> int:
    folder = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "metadata" / "game")
    if not folder.is_dir():
        print(f"{folder}: no such folder")
        return 1
    problems = check(folder)
    if problems:
        print(f"{folder.name}: holds more than metadata:")
        for p in problems:
            print("  " + p)
        return 1
    print(f"{folder.name}: metadata only (names, addresses, hooks, imports, the SHA-1)")
    print(summary(folder))
    return 0


if __name__ == "__main__":
    sys.exit(main())
