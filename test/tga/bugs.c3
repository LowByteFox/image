module test::tga::bugs;

import std::io;
import std::gfx::image;
import std::gfx::image::tga;

fn void assert_decode_rejected(char[] data, String label) @local
{
    Image? res = tga::decode(mem, data);
    if (try img = res)
    {
        alloc::free(mem, img.data);
        test::@check(false, "expected decode error for %s, but succeeded (%dx%d, channel=%s)",
            label, img.width, img.height, img.channel);
    }
}

fn void write_tga_header(char[] buf, char cmap_type, char img_type, ushort pal_len, char pal_bits,
    ushort w, ushort h, char bpp, char desc) @local
{
    buf[0] = 0; // id length
    buf[1] = cmap_type;
    buf[2] = img_type;
    buf[3] = 0; buf[4] = 0; // palette_start
    buf[5] = (char) (pal_len & 0xFF);
    buf[6] = (char) (pal_len >> 8);
    buf[7] = pal_bits;
    buf[8] = 0; buf[9] = 0;   // x origin
    buf[10] = 0; buf[11] = 0; // y origin
    buf[12] = (char) (w & 0xFF);
    buf[13] = (char) (w >> 8);
    buf[14] = (char) (h & 0xFF);
    buf[15] = (char) (h >> 8);
    buf[16] = bpp;
    buf[17] = desc;
}

// =========================================================================
// BUG-1: src/decoders/tga.c3:115-160 never decrements `rle_count` (`--rle_count;`
// missing at end of pixel loop), breaking every multi-packet RLE TGA.
// =========================================================================

fn void bug1_rle_run_then_run_24bpp() @test
{
    char[] data = $embed("data/bug1_rle_run_then_run_24bpp_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixels 0..1 = Red, Pixels 2..3 = Blue
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0xFF);
    test::eq(img.data[9], (char) 0x00); test::eq(img.data[10], (char) 0x00); test::eq(img.data[11], (char) 0xFF);
}

fn void bug1_rle_raw_then_run_24bpp() @test
{
    char[] data = $embed("data/bug1_rle_raw_then_run_24bpp_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixels: Red, Green, Blue, Blue
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0x00); test::eq(img.data[4], (char) 0xFF); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0xFF);
    test::eq(img.data[9], (char) 0x00); test::eq(img.data[10], (char) 0x00); test::eq(img.data[11], (char) 0xFF);
}

fn void bug1_rle_run_then_raw_24bpp() @test
{
    char[] data = $embed("data/bug1_rle_run_then_raw_24bpp_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixels: Red, Red, Green, Blue
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0xFF); test::eq(img.data[8], (char) 0x00);
    test::eq(img.data[9], (char) 0x00); test::eq(img.data[10], (char) 0x00); test::eq(img.data[11], (char) 0xFF);
}

fn void bug1_rle_gray8_multi_packet() @test
{
    char[] data = $embed("data/bug1_rle_gray8_multi_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0x10);
    test::eq(img.data[1], (char) 0x10);
    test::eq(img.data[2], (char) 0x80);
    test::eq(img.data[3], (char) 0xFF);
}

fn void bug1_rle_pal8_multi_packet() @test
{
    char[] data = $embed("data/bug1_rle_pal8_multi_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixels: Red, Red, Blue, Blue
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0xFF);
    test::eq(img.data[9], (char) 0x00); test::eq(img.data[10], (char) 0x00); test::eq(img.data[11], (char) 0xFF);
}

// =========================================================================
// BUG-2: src/decoders/tga.c3:167 uses `if (desc & 0x20)` instead of
// `if (!(desc & 0x20))`, inverting every TGA with height > 1.
// =========================================================================

fn void bug2_bottom_origin_desc00_flipped_to_top_down() @test
{
    char[] data = $embed("data/bug2_bottom_origin_2x2_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Row 0 (flipped from file row 1): Blue, White
    test::eq(img.data[0], (char) 0x00); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0xFF);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0xFF); test::eq(img.data[5], (char) 0xFF);
    // Row 1 (flipped from file row 0): Red, Green
    test::eq(img.data[6], (char) 0xFF); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0x00);
    test::eq(img.data[9], (char) 0x00); test::eq(img.data[10], (char) 0xFF); test::eq(img.data[11], (char) 0x00);
}

fn void bug2_top_origin_desc20_not_flipped() @test
{
    char[] data = $embed("data/bug2_top_origin_2x2_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Row 0 (unflipped): Red, Green
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0x00); test::eq(img.data[4], (char) 0xFF); test::eq(img.data[5], (char) 0x00);
    // Row 1 (unflipped): Blue, White
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0xFF);
    test::eq(img.data[9], (char) 0xFF); test::eq(img.data[10], (char) 0xFF); test::eq(img.data[11], (char) 0xFF);
}

fn void bug2_bottom_origin_odd_height_1x3() @test
{
    char[] data = $embed("data/bug2_bottom_origin_odd_1x3_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Row 0 = Blue, Row 1 = Green, Row 2 = Red
    test::eq(img.data[0], (char) 0x00); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0xFF);
    test::eq(img.data[3], (char) 0x00); test::eq(img.data[4], (char) 0xFF); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0xFF); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0x00);
}

fn void bug2_bottom_right_desc10_both_flips() @test
{
    char[] data = $embed("data/bug2_bottom_right_2x2_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Row 0: White, Blue; Row 1: Green, Red
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0xFF); test::eq(img.data[2], (char) 0xFF);
    test::eq(img.data[3], (char) 0x00); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0xFF);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0xFF); test::eq(img.data[8], (char) 0x00);
    test::eq(img.data[9], (char) 0xFF); test::eq(img.data[10], (char) 0x00); test::eq(img.data[11], (char) 0x00);
}

fn void bug2_top_right_desc30_hflip_only() @test
{
    char[] data = $embed("data/bug2_top_right_2x2_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Row 0: Green, Red; Row 1: White, Blue
    test::eq(img.data[0], (char) 0x00); test::eq(img.data[1], (char) 0xFF); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0xFF); test::eq(img.data[7], (char) 0xFF); test::eq(img.data[8], (char) 0xFF);
    test::eq(img.data[9], (char) 0x00); test::eq(img.data[10], (char) 0x00); test::eq(img.data[11], (char) 0xFF);
}

fn void bug2_bottom_origin_wide_row_700x2_exceeds_2048_temp() @test
{
    char[] data = $embed("data/bug2_vflip_wide_row_700x2_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 700);
    test::eq(img.height, 2);
    // Row 0 (flipped from file row 1): cols 0..698 = (0x10, 0x20, 0x30), col 699 = (0xFD, 0xFE, 0xFF)
    test::eq(img.data[0], (char) 0x10); test::eq(img.data[1], (char) 0x20); test::eq(img.data[2], (char) 0x30);
    test::eq(img.data[699 * 3 + 0], (char) 0xFD);
    test::eq(img.data[699 * 3 + 1], (char) 0xFE);
    test::eq(img.data[699 * 3 + 2], (char) 0xFF);
    // Row 1 (flipped from file row 0): cols 0..698 = (0xAA, 0xBB, 0xCC), col 699 = (0x01, 0x02, 0x03)
    sz row1 = 700 * 3;
    test::eq(img.data[row1 + 0], (char) 0xAA);
    test::eq(img.data[row1 + 1], (char) 0xBB);
    test::eq(img.data[row1 + 2], (char) 0xCC);
    test::eq(img.data[row1 + 699 * 3 + 0], (char) 0x01);
    test::eq(img.data[row1 + 699 * 3 + 1], (char) 0x02);
    test::eq(img.data[row1 + 699 * 3 + 2], (char) 0x03);
}

// =========================================================================
// BUG-3: src/decoders/tga.c3:249 checks `if (bpp != 0)` instead of
// `if (cmap_bpp != 0)`, making test_tga() reject ALL non-paletted TGAs.
// =========================================================================

fn void bug3_test_tga_accepts_non_paletted_truecolor_24bpp() @test
{
    char[] data = $embed("data/valid_24bpp_1x1.tga");
    ByteReader r;
    r.init(data);
    test::eq(tga::test_tga(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);
}

fn void bug3_test_tga_accepts_non_paletted_truecolor_32bpp() @test
{
    char[] data = $embed("data/rgba32_2x1.tga");
    ByteReader r;
    r.init(data);
    test::eq(tga::test_tga(&r)!!, true);
}

fn void bug3_test_tga_accepts_non_paletted_rgb15_and_rgb16() @test
{
    char[] d15 = $embed("data/rgb15_3x1.tga");
    char[] d16 = $embed("data/rgb16_3x1.tga");
    ByteReader r;

    r.init(d15);
    test::eq(tga::test_tga(&r)!!, true);
    r.init(d16);
    test::eq(tga::test_tga(&r)!!, true);
}

fn void bug3_test_tga_accepts_non_paletted_gray8_and_gray_alpha16() @test
{
    char[] g8 = $embed("data/gray8_3x1.tga");
    char[] g16 = $embed("data/gray_alpha16_2x1.tga");
    ByteReader r;

    r.init(g8);
    test::eq(tga::test_tga(&r)!!, true);
    r.init(g16);
    test::eq(tga::test_tga(&r)!!, true);
}

fn void bug3_test_tga_accepts_non_paletted_rle() @test
{
    char[] rle_rgb = $embed("data/rle_single_run_24bpp_4x1.tga");
    char[] rle_gray = $embed("data/rle_single_run_gray8_4x1.tga");
    ByteReader r;

    r.init(rle_rgb);
    test::eq(tga::test_tga(&r)!!, true);
    r.init(rle_gray);
    test::eq(tga::test_tga(&r)!!, true);
}

// =========================================================================
// BUG-5: src/decoders/tga.c3:82,110 ignore `stream.read(...)` return count,
// silently succeeding on truncated or 0-byte uncompressed pixel payloads.
// =========================================================================

fn void bug5_truncated_uncomp_24bpp_0px_rejected() @test
{
    char[] data = $embed("data/bug5_trunc_uncomp_24bpp_0px.tga");
    assert_decode_rejected(data, "uncompressed 24bpp 2x1 with 0 pixel bytes");
}

fn void bug5_truncated_uncomp_24bpp_midrow_rejected() @test
{
    char[] data = $embed("data/bug5_trunc_uncomp_24bpp_midrow.tga");
    assert_decode_rejected(data, "uncompressed 24bpp 2x1 truncated mid-row");
}

fn void bug5_truncated_uncomp_gray8_midimg_rejected() @test
{
    char[] data = $embed("data/bug5_trunc_uncomp_gray8_midimg.tga");
    assert_decode_rejected(data, "uncompressed gray8 2x2 truncated after row 0");
}

// =========================================================================
// BUG-6: src/decoders/tga.c3:33-68,136-137 never validate `colormap_type`,
// `type`, or indexed `bpp` in `load()`.
// =========================================================================

fn void bug6_invalid_colormap_type_2_rejected() @test
{
    char[] data = $embed("data/not_tga_cmap2.tga");
    assert_decode_rejected(data, "colormap_type=2");
}

fn void bug6_type_0_no_image_rejected() @test
{
    char[] data = $embed("data/bug6_type0_no_image.tga");
    assert_decode_rejected(data, "type=0 (no image data)");
}

fn void bug6_type_4_invalid_rejected() @test
{
    char[] data = $embed("data/bug6_type4_invalid.tga");
    assert_decode_rejected(data, "type=4 (unsupported)");
}

fn void bug6_cmap0_with_indexed_type1_rejected() @test
{
    char[] data = $embed("data/bug6_cmap0_type1_mismatch.tga");
    assert_decode_rejected(data, "cmap_type=0 with type=1");
}

fn void bug6_cmap1_with_truecolor_type2_rejected() @test
{
    char[] data = $embed("data/bug6_cmap1_type2_mismatch.tga");
    assert_decode_rejected(data, "cmap_type=1 with type=2");
}

fn void bug6_indexed_invalid_bpp24_rejected() @test
{
    char[] data = $embed("data/bug6_indexed_invalid_bpp24.tga");
    assert_decode_rejected(data, "indexed TGA with bpp=24");
}

// =========================================================================
// BUG-7: src/decoders/tga.c3:207-260 `is_tga()` accepts zero dimensions
// (`w < 0 || h < 0`), discards `io::skip` errors, and skips byte 17 (`desc`).
// =========================================================================

fn void bug7_test_tga_rejects_zero_width() @test
{
    char[] data = $embed("data/bug7_pal_w0_h1.tga");
    ByteReader r;
    r.init(data);
    test::eq(tga::test_tga(&r)!!, false);
}

fn void bug7_test_tga_rejects_zero_height() @test
{
    char[] data = $embed("data/bug7_pal_w1_h0.tga");
    ByteReader r;
    r.init(data);
    test::eq(tga::test_tga(&r)!!, false);
}

fn void bug7_test_tga_rejects_17b_truncated_paletted_header() @test
{
    char[] data = $embed("data/bug7_pal_trunc_17b.tga");
    ByteReader r;
    r.init(data);
    test::eq(tga::test_tga(&r)!!, false);
}

fn void bug7_test_tga_rejects_10b_skip_bypass_header() @test
{
    char[] data = $embed("data/bug7_nonpal_trunc_10b_skip_bypass.tga");
    ByteReader r;
    r.init(data);
    test::eq(tga::test_tga(&r)!!, false);
}

// =========================================================================
// BUG-8: src/decoders/tga.c3:95-97,140 compute `palette_len * pixel_sz` and
// `pal_idx * pixel_sz` in 16-bit `ushort`, failing/wrapping above 65535 bytes.
// =========================================================================

fn void bug8_pal16_over_64k_palette_and_index() @test
{
    ushort pal_len = 16385; // 16385 * 4 = 65540 > ushort::max (65535)
    sz pal_bytes = (sz) pal_len * 4;
    char[] buf = alloc::new_array(mem, char, 18 + pal_bytes + 2);
    defer alloc::free(mem, buf);

    write_tga_header(buf, 1, 1, pal_len, 32, 1, 1, 16, 0x20);
    // Entry 0 (fallback if pal_idx wraps to 0): BGRA(0x01, 0x02, 0x03, 0x04)
    buf[18 + 0] = 0x01; buf[18 + 1] = 0x02; buf[18 + 2] = 0x03; buf[18 + 3] = 0x04;
    // Entry 16384 (byte offset 65536): BGRA(0x33, 0x22, 0x11, 0xCC) -> RGBA(0x11, 0x22, 0x33, 0xCC)
    sz off = 18 + (sz) 16384 * 4;
    buf[off + 0] = 0x33; buf[off + 1] = 0x22; buf[off + 2] = 0x11; buf[off + 3] = 0xCC;
    // Pixel 0 index = 16384 (0x4000 little-endian)
    buf[18 + pal_bytes + 0] = 0x00;
    buf[18 + pal_bytes + 1] = 0x40;

    Image img = tga::decode(mem, buf)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    test::eq(img.data[3], (char) 0xCC);
}
