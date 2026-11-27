#!/usr/bin/env python3
"""为 SD 卡 raw 镜像写 GPT 分区表（不做任何对齐约束）。

sgdisk 会强制 2048 扇区对齐并拒绝某些显式边界，这里按扇区精确写入，
布局与 scripts/make_sd_image.sh 中的表一致。

用法：python3 scripts/make_gpt.py <镜像文件> <总扇区数>
"""
import struct
import sys
import uuid
import zlib

# (起始扇区, 扇区数, 名字)；userdata 用 0 表示直到 last_usable-1
LAYOUT = [
    (16384, 8192, "uboot"),
    (24576, 8192, "resource"),
    (32768, 8192, "misc"),
    (40960, 8192, "dtbo"),
    (49152, 2048, "vbmeta"),
    (51200, 101452, "boot"),
    (152652, 196608, "recovery"),
    (349260, 786432, "backup"),
    (1135692, 786432, "cache"),
    (1922124, 32768, "metadata"),
    (1954892, 2048, "baseparameter"),
    (1956940, 11112448, "super"),
    (13069388, 3145728, "swap"),
    (16215116, 0, "userdata"),
]

TYPE_LINUX = uuid.UUID("0FC63DAF-8483-4772-8E79-3D69D8477DE4")
TYPE_BASIC = uuid.UUID("EBD0A0A2-B9E5-4433-87C0-68B6B72699C7")


def entry_bytes(start, end, name, type_guid, unique):
    name_utf16 = name.encode("utf-16-le")[:72].ljust(72, b"\x00")
    return (
        type_guid.bytes_le
        + unique.bytes_le
        + struct.pack("<Q", start)
        + struct.pack("<Q", end)
        + struct.pack("<Q", 0)
        + name_utf16
    )


def main():
    path = sys.argv[1]
    total = int(sys.argv[2])

    first_usable = 34
    last_usable = total - 34

    entries = []
    for i, (start, size, name) in enumerate(LAYOUT, start=1):
        end = (last_usable if size == 0 else start + size - 1)
        gtype = TYPE_BASIC if name == "userdata" else TYPE_LINUX
        entries.append(entry_bytes(start, end, name, gtype, uuid.uuid4()))

    # 剩余条目填零
    entries_blob = b"".join(entries)
    entries_blob = entries_blob.ljust(128 * 128, b"\x00")
    entries_crc = zlib.crc32(entries_blob) & 0xFFFFFFFF

    disk_guid = uuid.uuid4()

    def make_header(cur_lba, other_lba, entries_lba):
        hdr = struct.pack(
            "<8sIIIIQQQQ16sQIII",
            b"EFI PART",
            0x00010000,          # revision
            92,                  # header size
            0,                   # header crc (占位)
            0,                   # reserved
            cur_lba,
            other_lba,
            first_usable,
            last_usable,
            disk_guid.bytes_le,
            entries_lba,
            128,                 # 条目数
            128,                 # 条目大小
            entries_crc,
        )
        crc = zlib.crc32(hdr) & 0xFFFFFFFF
        hdr = hdr[:16] + struct.pack("<I", crc) + hdr[20:]
        return hdr.ljust(512, b"\x00")

    primary_hdr = make_header(1, total - 1, 2)
    backup_hdr = make_header(total - 1, 1, total - 33)

    with open(path, "r+b") as f:
        # 保护性 MBR：446 字节引导代码 + 446 处的分区记录 + 510 处签名
        pmbr = b"\x00" * 446
        pmbr += b"\x00\x00\x02\x00\xEE\xFF\xFF\xFF" + struct.pack("<I", 1) + struct.pack("<I", total - 1)
        pmbr = pmbr.ljust(510, b"\x00") + b"\x55\xAA"
        f.seek(0)
        f.write(pmbr)

        # 主 GPT
        f.seek(512)
        f.write(primary_hdr)
        f.seek(2 * 512)
        f.write(entries_blob)

        # 备份 GPT
        f.seek((total - 33) * 512)
        f.write(entries_blob)
        f.seek((total - 1) * 512)
        f.write(backup_hdr)

    print("GPT 写入完成：%d 个分区，first_usable=%d last_usable=%d" % (len(LAYOUT), first_usable, last_usable))


if __name__ == "__main__":
    main()
