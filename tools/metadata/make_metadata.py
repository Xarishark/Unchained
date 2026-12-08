"""Writes metadata/game from your copy of Whiplash: the files a build without the game needs (XBE_FROM_METADATA in
the SDK's XbeRecomp.cmake), so CI can build releases with no game files anywhere. Run it once, and again only when
config/game.toml, src/game's hooks or the recompiler change what it writes.

  python3 tools/metadata/make_metadata.py <disc image (.iso), game folder or default.xbe> --recomp <xbe_recomp>

The copy is read where it is, and default.xbe goes to a temporary folder outside the repo, as does everything
xbe_recomp writes; both are deleted at the end. Only five files are kept, in metadata/game: image_symbols.h,
x86_recomp_shared.h, hook_exports.h, imports.def (names, addresses, hooks and imports) and xbe.sha1. Then
check_metadata.py checks they hold nothing else. A copy extract-xiso patched has its byte set back first, as the
game does (common/release.h).
"""
import argparse
import hashlib
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # check_metadata beside it, also under python -I
from check_metadata import RELEASE_SHA1, check, summary  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
KEEP = ["image_symbols.h", "x86_recomp_shared.h", "hook_exports.h", "imports.def"]
XISO_PATCH = (0x123921, 0xEB, 0x7D)  # extract-xiso's media check patch: offset, patched, retail

# XDVDFS, as sdk/runtime/kernel/disc.cpp reads it
SECTOR = 2048
PARTITIONS = (0, 0x18300000)  # an xiso, or a full Redump image's game partition
MAGIC = b"MICROSOFT*XBOX*MEDIA"


def xbe_from_image(path: Path) -> bytes:
    with path.open("rb") as f:
        for base in PARTITIONS:
            f.seek(base + 32 * SECTOR)
            volume = f.read(SECTOR)
            if len(volume) < SECTOR or volume[:20] != MAGIC or volume[0x7EC:0x7EC + 20] != MAGIC:
                continue
            root_sector, root_size = struct.unpack_from("<II", volume, 0x14)
            f.seek(base + root_sector * SECTOR)
            table = f.read(root_size)
            todo, seen = [0], set()
            while todo:
                at = todo.pop()
                if at in seen or at + 0xE > len(table):
                    continue
                seen.add(at)
                left, right, sector, size = struct.unpack_from("<HHII", table, at)
                if left == 0xFFFF:
                    continue
                length = table[at + 0xD]
                name = table[at + 0xE:at + 0xE + length].decode("latin-1")
                if name.lower() == "default.xbe":
                    f.seek(base + sector * SECTOR)
                    return f.read(size)
                if left:
                    todo.append(left * 4)
                if right:
                    todo.append(right * 4)
            raise SystemExit(f"{path.name}: no default.xbe on the disc")
    raise SystemExit(f"{path.name}: not an Xbox disc image")


def read_xbe(source: Path) -> bytes:
    if source.is_dir():
        return (source / "default.xbe").read_bytes()
    if source.suffix.lower() == ".xbe":
        return source.read_bytes()
    return xbe_from_image(source)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", type=Path, help="the disc image, game folder or default.xbe")
    parser.add_argument("--recomp", type=Path, required=True, help="an xbe_recomp built from this repo's sdk")
    args = parser.parse_args()

    source = args.source.resolve()
    if source.is_relative_to(REPO):
        raise SystemExit("Keep the game's copy outside the repo folder.")
    xbe = bytearray(read_xbe(source))
    sha = hashlib.sha1(xbe).hexdigest()
    if sha != RELEASE_SHA1:
        at, patched, retail = XISO_PATCH
        if at < len(xbe) and xbe[at] == patched:
            xbe[at] = retail
            sha = hashlib.sha1(xbe).hexdigest()
            print("extract-xiso's media check patch set back")
    if sha != RELEASE_SHA1:
        raise SystemExit(f"default.xbe SHA-1 {sha} is not Whiplash USA's {RELEASE_SHA1}")

    out = REPO / "metadata" / "game"
    with tempfile.TemporaryDirectory(prefix="unchained-metadata-") as temp:
        temp = Path(temp)
        (temp / "default.xbe").write_bytes(xbe)
        generated = temp / "generated"
        generated.mkdir()
        # the repo's config and the SDK's XDK layouts, the xbe and the output in the temporary folder
        subprocess.run([str(args.recomp.resolve()), "config/game.toml", str(temp / "default.xbe"), str(generated),
                        "--xdk", str(REPO / "sdk" / "xdk")], cwd=REPO, check=True, stdout=subprocess.DEVNULL)
        if out.exists():
            shutil.rmtree(out)
        out.mkdir(parents=True)
        for name in KEEP:
            shutil.copyfile(generated / name, out / name)
        (out / "xbe.sha1").write_text(sha + "\n")
    # the temporary folder, the xbe and the generated code with it, is gone here

    problems = check(out)
    if problems:
        shutil.rmtree(out)
        print("The output held more than metadata, so it was deleted:")
        for p in problems:
            print("  " + p)
        return 1
    print(f"metadata/game written, metadata only:\n{summary(out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
