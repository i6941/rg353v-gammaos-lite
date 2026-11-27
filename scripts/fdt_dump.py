#!/usr/bin/env python3
"""极简 FDT(dtb) 解析器：按关键字打印节点及其属性。

用法:
    python scripts/fdt_dump.py <file.dtb> [关键字]

关键字为空时打印全部节点路径。
"""
import struct
import sys

FDT_MAGIC = 0xD00DFEED
FDT_BEGIN_NODE = 1
FDT_END_NODE = 2
FDT_PROP = 3
FDT_NOP = 4
FDT_END = 9


def _align4(n):
    return (n + 3) & ~3


def _strtab(blob, off):
    end = blob.find(b"\x00", off)
    return blob[off:end].decode("utf-8", "replace")


def parse(blob):
    if len(blob) < 40:
        raise ValueError("too small")
    magic, totalsize, off_struct, off_strings = struct.unpack(">IIII", blob[:16])
    if magic != FDT_MAGIC:
        raise ValueError("bad magic 0x%x" % magic)
    size_struct = struct.unpack(">I", blob[36:40])[0]

    nodes = []          # (path, [(name, raw_bytes)])
    stack = []
    path = ""
    pos = off_struct
    end = off_struct + size_struct
    while pos < end:
        tok = struct.unpack(">I", blob[pos:pos + 4])[0]
        pos += 4
        if tok == FDT_BEGIN_NODE:
            name = _strtab(blob, pos)
            pos = _align4(pos + len(name) + 1)
            path = path.rstrip("/") + "/" + name if name else (path or "/")
            stack.append((path, []))
        elif tok == FDT_END_NODE:
            if stack:
                nodes.append(stack.pop())
            path = "/".join(path.rstrip("/").split("/")[:-1]) or "/"
        elif tok == FDT_PROP:
            length, nameoff = struct.unpack(">II", blob[pos:pos + 8])
            pos += 8
            raw = blob[pos:pos + length]
            pos = _align4(pos + length)
            if stack:
                stack[-1][1].append((_strtab(blob, off_strings + nameoff), raw))
        elif tok == FDT_NOP:
            continue
        elif tok == FDT_END:
            break
        else:
            raise ValueError("bad token %d at 0x%x" % (tok, pos - 4))
    return nodes


def render(raw):
    if raw.endswith(b"\x00") and raw.count(b"\x00") == 1:
        txt = raw[:-1].decode("utf-8", "replace")
        if all(32 <= ord(c) < 127 for c in txt):
            return '"%s"' % txt
    if len(raw) and len(raw) % 4 == 0:
        vals = struct.unpack(">%dI" % (len(raw) // 4), raw)
        if all(v < (1 << 32) for v in vals):
            return "<" + " ".join("0x%x" % v for v in vals) + ">"
    return "<" + raw.hex() + ">"


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    blob = open(sys.argv[1], "rb").read()
    key = sys.argv[2].lower() if len(sys.argv) > 2 else ""
    nodes = parse(blob)
    for path, props in nodes:
        if key and key not in path.lower() and not any(key in n.lower() for n, _ in props):
            continue
        print(path)
        for name, raw in props:
            print("    %s = %s" % (name, render(raw)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
