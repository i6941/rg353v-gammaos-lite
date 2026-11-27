#!/usr/bin/env python3
"""探测 Rockchip 固件结构（RKFW/RKAF），列出内部分区表。

用途：确认 GammaOS Core Beta3 的 .img 是 RKFW 包还是磁盘镜像，并读出 boot/vendor/
      resource(DTB)/parameter 等分区在包内的偏移，供后续提取。
用法：python3 scripts/rkfw_probe.py <firmware.img> [--extract DIR]
"""
import sys, struct, os, hashlib

MAGICS = [b'RKFW', b'RKAF', b'RKBOOT', b'RKTAG', b'PARM']

def scan_magics(path, limit=4 * 1024 * 1024):
    hits = []
    with open(path, 'rb') as f:
        data = f.read(limit)
    for m in MAGICS:
        start = 0
        while True:
            i = data.find(m, start)
            if i < 0:
                break
            hits.append((i, m.decode()))
            start = i + 1
            if len(hits) > 40:
                return hits
    return sorted(hits)

def parse_rkaf(path, off):
    with open(path, 'rb') as f:
        f.seek(off)
        head = f.read(0x8000)
    if head[:4] != b'RKAF':
        return None
    length = struct.unpack_from('<I', head, 4)[0]
    model = head[8:8 + 0x22].split(b'\0')[0].decode(errors='replace')
    manufacturer = head[0x2a:0x2a + 0x38].split(b'\0')[0].decode(errors='replace')
    # RKAF: magic(4) length(4) model(0x22) manufacturer(0x38) version(0x18?) ...
    # 分区表数量字段在 0x8000 段内不固定，做启发式：在头部 0x100 内找 1..64 的计数
    parts = []
    for cnt_off in range(0x80, 0x140, 4):
        cnt = struct.unpack_from('<I', head, cnt_off)[0]
        if not (1 <= cnt <= 40):
            continue
        tbl = cnt_off + 4
        ok = True
        cand = []
        for i in range(cnt):
            e = tbl + i * 0x70
            if e + 0x70 > len(head):
                ok = False
                break
            name = head[e:e + 32].split(b'\0')[0]
            fname = head[e + 32:e + 32 + 60].split(b'\0')[0]
            pos, size = struct.unpack_from('<II', head, e + 92)
            if not name or not all(32 <= c < 127 for c in name):
                ok = False
                break
            cand.append((name.decode(), fname.decode(errors='replace'), pos, size))
        if ok and cand:
            parts = cand
            break
    return {'length': length, 'model': model, 'manufacturer': manufacturer, 'parts': parts}

def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    path = sys.argv[1]
    print('file:', path, 'size:', os.path.getsize(path), 'mod512:', os.path.getsize(path) % 512)
    print('md5:', hashlib.md5(open(path, 'rb').read(64 * 1024 * 1024)).hexdigest(), '(first 64MB)')
    hits = scan_magics(path)
    print('magic hits:', hits[:20])
    for off, name in hits:
        if name == 'RKFW':
            with open(path, 'rb') as f:
                f.seek(off)
                h = f.read(0x100)
            print('RKFW header:', h[:0x66].hex())
            print('  version=', h[4:8].hex(), 'chip=', h[0x2c:0x34])
            for field in (0x14, 0x18, 0x1c, 0x20, 0x24, 0x28):
                print('  u32@%#x =' % field, struct.unpack_from('<I', h, field)[0])
        if name == 'RKAF':
            info = parse_rkaf(path, off)
            print('RKAF at', hex(off), info if info else 'parse failed')
    return 0

if __name__ == '__main__':
    sys.exit(main())
