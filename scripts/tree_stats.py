#!/usr/bin/env python3
"""统计 git ls-tree -r -l --full-tree 输出（files.txt）的规模。

用法：python3 scripts/tree_stats.py /home/aosp/files.txt [topN]
输出：blob 数、总字节数、总 GiB、以及最大的 N 个文件。
"""
import sys

path = sys.argv[1]
topn = int(sys.argv[2]) if len(sys.argv) > 2 else 10

blobs = 0
total = 0
biggest = []

with open(path, encoding="utf-8", errors="surrogateescape") as f:
    for line in f:
        if "\t" not in line:
            continue
        meta, name = line.rstrip("\n").split("\t", 1)
        parts = meta.split()
        if len(parts) < 4:
            continue
        mode, otype, sha, size = parts[0], parts[1], parts[2], parts[3]
        if otype != "blob":
            continue
        try:
            n = int(size)
        except ValueError:
            continue
        blobs += 1
        total += n
        biggest.append((n, name))

biggest.sort(reverse=True)
print("blobs=%d total_bytes=%d total_gib=%.2f" % (blobs, total, total / 1024 ** 3))
print("最大 %d 个文件：" % topn)
for n, name in biggest[:topn]:
    print("  %10.1f MB  %s" % (n / 1024 / 1024, name))
