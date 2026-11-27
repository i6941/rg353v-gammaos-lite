#!/usr/bin/env python3
"""列出 / 提取 Rockchip RKFW 固件包内分区。

结构（实测于 GammaOS Core Beta3）：
  文件头 "RKFW"(4) ... 内嵌 "RKAF" 头（本文件在 0x6ea26），RKAF 之后紧跟数据区。
  分区表项 0x70 字节：name[32] filename[60] + 5 个 u32。
  实测字段含义：u32[1] = 数据相对 RKAF 起点的偏移；u32[3] = 分区大小（近似值）。
  分区真实长度用「下一分区起点 − 本分区起点」计算，再用镜像自身头部修正。

用法：
  python3 scripts/rkfw_extract.py firmware.img --list
  python3 scripts/rkfw_extract.py firmware.img --extract work/beta3 [分区名...]
"""
import sys, os, struct

def find_rkaf(f, limit=8 * 1024 * 1024):
    f.seek(0)
    data = f.read(limit)
    i = data.find(b'RKAF')
    return i if i >= 0 else None

def parse(path):
    with open(path, 'rb') as f:
        off = find_rkaf(f)
        if off is None:
            raise SystemExit('no RKAF found')
        f.seek(off)
        h = f.read(0x4000)
    if h.find(b'package-file') < 0:
        raise SystemExit('no partition table')
    tbl = h.find(b'package-file')
    parts = []
    k = 0
    while True:
        e = h[tbl + k * 0x70: tbl + (k + 1) * 0x70]
        if len(e) < 0x70:
            break
        name = e[:32].split(b'\0')[0].decode(errors='replace')
        fname = e[32:92].split(b'\0')[0].decode(errors='replace')
        if not name:
            break
        _, rel, _, approx, _ = struct.unpack_from('<5I', e, 92) if len(e) >= 112 else (0,)*5
        parts.append({'name': name, 'file': fname, 'rel': rel, 'approx': approx})
        k += 1
    parts.sort(key=lambda p: p['rel'])
    total = os.path.getsize(path)
    for p in parts:
        p['start'] = off + p['rel']
    for i, p in enumerate(parts):
        nxt = parts[i + 1]['start'] if i + 1 < len(parts) else total
        p['span'] = max(0, nxt - p['start'])
    return {'rkaf_off': off, 'parts': parts, 'filesize': total}

def main():
    if len(sys.argv) < 3:
        print(__doc__); return 1
    path, mode = sys.argv[1], sys.argv[2]
    info = parse(path)
    if mode == '--list':
        print('rkaf_off=%#x filesize=%d' % (info['rkaf_off'], info['filesize']))
        for p in info['parts']:
            print('%-14s %-28s start=%#010x span=%10d approx=%#x' %
                  (p['name'], p['file'], p['start'], p['span'], p['approx']))
        return 0
    if mode == '--extract':
        outdir = sys.argv[3] if len(sys.argv) > 3 else 'work/beta3'
        wanted = set(sys.argv[4:]) or None
        os.makedirs(outdir, exist_ok=True)
        with open(path, 'rb') as f:
            for p in info['parts']:
                if wanted and p['name'] not in wanted:
                    continue
                if p['file'] == 'RESERVED':
                    continue
                dst = os.path.join(outdir, p['name'] + '.img')
                f.seek(p['start'])
                left = p['span']
                with open(dst, 'wb') as o:
                    while left > 0:
                        b = f.read(min(8 << 20, left))
                        if not b:
                            break
                        o.write(b); left -= len(b)
                print('%-14s -> %s (%d bytes)' % (p['name'], dst, os.path.getsize(dst)))
        return 0
    print(__doc__); return 1

if __name__ == '__main__':
    sys.exit(main())
