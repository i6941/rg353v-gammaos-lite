#!/usr/bin/env python3
"""在任意大文件/磁盘镜像里扫描 FDT(dtb) 魔法字并导出。

用法:
    python scripts/scan_fdt.py <镜像> <输出目录> [最少字节数]
"""
import os
import struct
import sys

MAGIC = b"\xd0\x0d\xfe\xed"
CHUNK = 64 * 1024 * 1024


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, outdir = sys.argv[1], sys.argv[2]
    min_size = int(sys.argv[3]) if len(sys.argv) > 3 else 4096
    os.makedirs(outdir, exist_ok=True)

    total = os.path.getsize(src)
    found = []
    with open(src, "rb") as f:
        off = 0
        prev = b""
        while off < total:
            buf = f.read(CHUNK)
            if not buf:
                break
            data = prev + buf
            base = off - len(prev)
            i = 0
            while True:
                j = data.find(MAGIC, i)
                if j < 0:
                    break
                if j + 8 <= len(data):
                    size = struct.unpack(">I", data[j + 4:j + 8])[0]
                    abs_off = base + j
                    if 0 < size <= 8 * 1024 * 1024:
                        found.append((abs_off, size))
                i = j + 4
            prev = buf[-8:]
            off += len(buf)
            if off % (512 * 1024 * 1024) < CHUNK:
                print("  scanned %d MB" % (off // (1024 * 1024)), flush=True)

    print("candidates: %d" % len(found))
    with open(src, "rb") as f:
        for idx, (abs_off, size) in enumerate(found):
            if size < min_size:
                continue
            f.seek(abs_off)
            blob = f.read(size)
            if not blob.startswith(MAGIC):
                continue
            path = os.path.join(outdir, "fdt_%03d_0x%x.dtb" % (idx, abs_off))
            with open(path, "wb") as out:
                out.write(blob)
            print("  %s  size=%d" % (path, size))
    return 0


if __name__ == "__main__":
    sys.exit(main())
