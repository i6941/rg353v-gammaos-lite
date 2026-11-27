#!/usr/bin/env python3
"""扫描 raw super 镜像里的 ext4 文件系统，输出偏移、大小和卷标。

用途：在没有 lpunpack/lpdump 的环境里快速确认 super 内各逻辑分区的位置和大小
（Android 每个逻辑分区通常就是一个 ext4）。等 AOSP 的 partition_tools 编好后，
仍应以 lpdump 的元数据为准。

用法：python3 scripts/scan_super_ext4.py /path/to/super.raw.img
"""
import sys, struct, mmap, os

BLOCK = 4096
SB_OFF = 1024          # ext4 超级块在分区内的偏移
MAGIC_AT = SB_OFF + 0x38  # 0x53 0xEF 小端
EXT4_MAGIC = b"\x53\xef"


def parse_sb(buf, p):
    """p 指向 ext4 超级块起点"""
    s_inodes_count, s_blocks_lo = struct.unpack_from("<II", buf, p)
    s_log_block_size, = struct.unpack_from("<I", buf, p + 24)
    s_blocks_hi, = struct.unpack_from("<I", buf, p + 0x150)
    s_feature_incompat, = struct.unpack_from("<I", buf, p + 0x60)
    label = bytes(buf[p + 0x78:p + 0x78 + 16]).split(b"\x00")[0].decode("ascii", "replace")
    bs = 1024 << s_log_block_size
    blocks = s_blocks_lo | ((s_blocks_hi << 32) if s_feature_incompat & 0x80 else 0)
    return bs, blocks, label


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    path = sys.argv[1]
    size = os.path.getsize(path)
    print("镜像 %s  %.1f GB" % (path, size / 1e9))
    hits = []
    with open(path, "rb") as f:
        mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        off = 0
        while off + SB_OFF + 0x40 < size:
            if mm[off + MAGIC_AT:off + MAGIC_AT + 2] == EXT4_MAGIC:
                hits.append(off)
            off += BLOCK
        print("候选 ext4 分区数: %d" % len(hits))
        for h in hits:
            try:
                bs, blocks, label = parse_sb(mm, h + SB_OFF)
                total = bs * blocks
                print("offset=%#013x (%10d)  block=%d  blocks=%d  size=%.2f GB  label=%r"
                      % (h, h, bs, blocks, total / 1e9, label))
            except Exception as e:
                print("offset=%#x 解析失败: %s" % (h, e))
        mm.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
