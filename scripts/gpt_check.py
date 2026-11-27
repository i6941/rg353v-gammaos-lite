#!/usr/bin/env python3
"""只读校验 raw 镜像里的 GPT：打印 MBR 签名、主/备头字段、CRC 是否匹配。

用法：python3 scripts/gpt_check.py <镜像文件>
"""
import struct
import sys
import zlib


def dump_header(f, lba, label):
    f.seek(lba * 512)
    raw = f.read(92)
    sig = raw[:8].decode("ascii", "replace")
    rev, hsize, crc, rsv = struct.unpack("<IIII", raw[8:24])
    cur, back, first, last = struct.unpack("<QQQQ", raw[24:56])
    entries_lba, n, esize, ecrc = struct.unpack("<QIII", raw[72:92])
    calc = zlib.crc32(raw[:16] + b"\x00\x00\x00\x00" + raw[20:]) & 0xFFFFFFFF
    print("%s: sig=%r rev=%#x hsize=%d crc=%#x calc=%#x match=%s" % (label, sig, rev, hsize, crc, calc, crc == calc))
    print("    cur=%d backup=%d first_usable=%d last_usable=%d entries_lba=%d n=%d esize=%d ecrc=%#x"
          % (cur, back, first, last, entries_lba, n, esize, ecrc))
    f.seek(entries_lba * 512)
    blob = f.read(n * esize)
    got = zlib.crc32(blob) & 0xFFFFFFFF
    print("    entries crc=%#x calc=%#x match=%s" % (ecrc, got, ecrc == got))
    return entries_lba, n, esize, blob


def main():
    path = sys.argv[1]
    with open(path, "rb") as f:
        f.seek(446)
        mbr = f.read(16)
        f.seek(510)
        sig = f.read(2)
        print("MBR: boot_flag=%#x type=%#x start_lba=%d size=%d sig=%r"
              % (mbr[0], mbr[4], struct.unpack("<I", mbr[8:12])[0], struct.unpack("<I", mbr[12:16])[0], sig))
        dump_header(f, 1, "primary")
        size = __import__("os").path.getsize(path) // 512
        print("总扇区: %d" % size)
        dump_header(f, size - 1, "backup")


if __name__ == "__main__":
    main()
