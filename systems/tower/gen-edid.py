#!/usr/bin/env python3
"""Generate a 2560x1440@120 HDR10 EDID (base block + CEA-861 extension).

The EDID describes a virtual HDMI 2.0 sink: BT.2020 primaries, PQ (ST 2084)
HDR static metadata, 10/12-bit deep colour and a 600 MHz TMDS clock limit so
that 2560x1440 at 119.88 Hz with 10 bpc fits (497.25 MHz TMDS clock).
"""

import struct
import sys

WIDTH = 2560
HEIGHT = 1440
REFRESH = 120
# CVT: cvt -r 2560 1440 119.88
PIXEL_CLOCK_KHZ = 497250
H_ACTIVE, H_FP, H_SYNC, H_TOTAL = 2560, 48, 32, 2720
V_ACTIVE, V_FP, V_SYNC, V_TOTAL = 1440, 3, 5, 1525

# 1920x1080@60 CEA-861 fallback timing.
PIXEL_CLOCK_1080_KHZ = 148500
H_ACTIVE_1080, H_FP_1080, H_SYNC_1080, H_TOTAL_1080 = 1920, 88, 44, 2200
V_ACTIVE_1080, V_FP_1080, V_SYNC_1080, V_TOTAL_1080 = 1080, 4, 5, 1125


def checksum(block: bytearray) -> None:
    block[127] = (-sum(block[:127])) & 0xFF


def xy(value: float) -> int:
    """EDID chromaticity is an unsigned 10 bit fraction of 1024."""
    return round(value * 1024)


def dtd(
    pixel_clock_khz,
    h_active,
    h_fp,
    h_sync,
    h_total,
    v_active,
    v_fp,
    v_sync,
    v_total,
    h_size_mm,
    v_size_mm,
    positive_hsync,
    positive_vsync,
    interlace=False,
) -> bytes:
    h_blank = h_total - h_active
    v_blank = v_total - v_active
    flags = 0x18  # digital separate sync
    if positive_vsync:
        flags |= 0x04
    if positive_hsync:
        flags |= 0x02
    if interlace:
        flags |= 0x80

    out = bytearray(18)
    struct.pack_into("<H", out, 0, pixel_clock_khz // 10)
    out[2] = h_active & 0xFF
    out[3] = h_blank & 0xFF
    out[4] = ((h_active >> 8) << 4) | (h_blank >> 8)
    out[5] = v_active & 0xFF
    out[6] = v_blank & 0xFF
    out[7] = ((v_active >> 8) << 4) | (v_blank >> 8)
    out[8] = h_fp & 0xFF
    out[9] = h_sync & 0xFF
    out[10] = ((v_fp & 0x0F) << 4) | (v_sync & 0x0F)
    out[11] = ((h_fp >> 8) << 6) | ((h_sync >> 8) << 4) | ((v_fp >> 4) << 2) | (v_sync >> 4)
    out[12] = h_size_mm & 0xFF
    out[13] = v_size_mm & 0xFF
    out[14] = ((h_size_mm >> 8) << 4) | (v_size_mm >> 8)
    out[15] = 0  # horizontal border
    out[16] = 0  # vertical border
    out[17] = flags
    return bytes(out)


def range_limits(v_min, v_max, h_min, h_max, max_pclk_10mhz) -> bytes:
    out = bytearray(18)
    out[0:3] = b"\x00\x00\x00"
    out[3] = 0xFD  # range limits
    out[4] = 0x00  # offsets for EDID 1.4
    out[5] = v_min
    out[6] = v_max
    out[7] = h_min
    out[8] = h_max
    out[9] = max_pclk_10mhz
    out[10] = 0x00  # default GTF / CVT
    out[11] = 0x0A
    out[12:18] = b"\x20" * 6
    return bytes(out)


def name_descriptor(text: str) -> bytes:
    payload = (text.encode("ascii") + b"\n")[:13].ljust(13, b"\x20")
    out = bytearray(18)
    out[0:3] = b"\x00\x00\x00"
    out[3] = 0xFC  # display product name
    out[4] = 0x00
    out[5:18] = payload
    return bytes(out)


def data_block(tag: int, payload: bytes) -> bytes:
    assert len(payload) <= 31
    return bytes([(tag << 5) | len(payload)]) + payload


def base_block() -> bytes:
    b = bytearray(128)
    b[0:8] = bytes([0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00])

    # Manufacturer "VHD", product 0x1444, serial derived from the mode.
    b[8:10] = struct.pack(">H", (22 << 10) | (8 << 5) | 4)
    b[10:12] = struct.pack("<H", 0x1444)
    b[12:16] = struct.pack("<I", (WIDTH << 16) | (HEIGHT << 4) | 4)
    b[16] = 1  # week
    b[17] = 2026 - 1990
    b[18] = 1  # EDID 1.3 (required by the HDMI specification)
    b[19] = 3
    b[20] = 0x80  # digital input (EDID 1.3; HDMI signalled by the VSDB)
    b[21] = 60  # 60 cm
    b[22] = 34  # 34 cm
    b[23] = 120  # gamma 2.2
    b[24] = 0x0B  # RGB + YCbCr 4:4:4, preferred timing, continuous frequency

    # BT.2020 primaries / D65 white point.
    coords = [
        (0.708, 0.292),  # red
        (0.170, 0.797),  # green
        (0.131, 0.046),  # blue
        (0.3127, 0.3290),  # white
    ]
    values = [xy(c) for point in coords for c in point]
    b[25] = ((values[0] & 3) << 6) | ((values[1] & 3) << 4) | ((values[2] & 3) << 2) | (values[3] & 3)
    b[26] = ((values[4] & 3) << 6) | ((values[5] & 3) << 4) | ((values[6] & 3) << 2) | (values[7] & 3)
    for i in range(8):
        b[27 + i] = values[i] >> 2

    b[35:38] = b"\x00\x00\x00"  # established timings
    b[38:54] = b"\x01\x01" * 8  # standard timings unused

    details = [
        dtd(PIXEL_CLOCK_KHZ, H_ACTIVE, H_FP, H_SYNC, H_TOTAL,
            V_ACTIVE, V_FP, V_SYNC, V_TOTAL, 597, 336, True, False),
        dtd(PIXEL_CLOCK_1080_KHZ, H_ACTIVE_1080, H_FP_1080, H_SYNC_1080, H_TOTAL_1080,
            V_ACTIVE_1080, V_FP_1080, V_SYNC_1080, V_TOTAL_1080, 597, 336, True, True),
        range_limits(24, 120, 30, 200, 60),
        name_descriptor("VHD 1440p120"),
    ]
    for i, d in enumerate(details):
        b[54 + 18 * i:72 + 18 * i] = d

    b[126] = 1  # one CEA extension
    checksum(b)
    return bytes(b)


def cea_block() -> bytes:
    b = bytearray(128)
    b[0] = 0x02  # CEA-861 extension
    b[1] = 0x03  # revision 3
    # Data block collection ends here; no detailed timings in the extension.
    blocks = bytearray()
    b[3] = 0xA0  # underscan + YCbCr 4:4:4 supported

    # Short video descriptors: 720p60, 1080p60, 1080p50 (safe fallbacks).
    blocks += data_block(0x02, bytes([1, 4, 16, 31, 95]))

    # HDMI 1.4b VSDB: physical address 1.0.0.0, 10/12/16-bit deep colour,
    # YCbCr 4:4:4 deep colour, 600 MHz max TMDS clock, HDMI video present.
    blocks += data_block(0x03, bytes([
        0x03, 0x0C, 0x00,  # HDMI OUI (LSB first)
        0x10, 0x00,        # source physical address 1.0.0.0
        0x78,              # DC_48 | DC_36 | DC_30 | DC_Y444
        68,                # max TMDS clock = 340 MHz (HDMI 1.4b limit)
        0x20,              # HDMI_Video_present
        0x00,              # no 3D present
        0x20,              # HDMI_VIC_LEN = 1, HDMI_3D_LEN = 0
        0x01,              # HDMI VIC 1 (4K30)
    ]))

    # HDMI Forum VSDB (OUI C4-5D-D8): version 1, 600 MHz character rate.
    blocks += data_block(0x03, bytes([
        0xD8, 0x5D, 0xC4,  # HDMI Forum OUI (LSB first)
        0x01,              # version
        120,               # max TMDS character rate = 120 * 5 MHz = 600 MHz
        0x80,              # SCDC present
        0x00,              # cable status flags
    ]))

    # Video capability data block (selectable RGB/YCC quantization).
    blocks += data_block(0x07, bytes([0x00, 0xC8]))
    # Extended colourimetry: BT.2020 RGB + YCC + cYCC.
    blocks += data_block(0x07, bytes([0x05, 0xE0, 0x00]))
    # HDR static metadata: PQ + traditional gamma SDR, type 1.
    blocks += data_block(0x07, bytes([
        0x06,  # extended tag: HDR static metadata
        0x05,  # SDR + SMPTE ST 2084 PQ
        0x01,  # static metadata type 1
    ]))

    b[2] = 4 + len(blocks)
    b[4:4 + len(blocks)] = blocks
    checksum(b)
    return bytes(b)


def main(path: str) -> None:
    with open(path, "wb") as f:
        f.write(base_block() + cea_block())


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "1440p120-hdr.bin")
