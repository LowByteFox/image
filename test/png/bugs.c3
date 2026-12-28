module test::png::bugs;

import std::io;
import std::gfx::image;
import std::gfx::image::png;

fn void assert_rejected_after_header(char[] data, String label) @local
{
    Image? res = png::decode(mem, data);
    if (try img = res)
    {
        alloc::free(mem, img.data);
        test::@check(false, "expected decode error for %s, but succeeded (%dx%d, channel=%s)",
            label, img.width, img.height, img.channel);
        return;
    }
    if (catch err = res)
    {
        test::@check(err != png::NOT_PNG,
            "expected %s to fail past PNG signature check, but got NOT_PNG", label);
    }
}

fn void assert_invalid_or_large_dims(char[] data, String label) @local
{
    Image? res = png::decode(mem, data);
    if (try img = res)
    {
        alloc::free(mem, img.data);
        test::@check(false, "expected dimension error for %s, but succeeded (%dx%d)",
            label, img.width, img.height);
        return;
    }
    if (catch err = res)
    {
        test::@check(err == image::INVALID_DIMENSIONS || err == image::DIMENSIONS_TOO_LARGE,
            "expected INVALID_DIMENSIONS or DIMENSIONS_TOO_LARGE for %s, got %s", label, err);
    }
}

// =========================================================================
// BUG-1: src/decoders/png.c3:610 has SIGNATURE[6] == 25 (0x19) instead of 26 (0x1A),
// causing every valid PNG to fail check_header() with NOT_PNG and test_png() to return false.
// =========================================================================

fn void bug1_valid_signature_decodes_1x1_rgb() @test
{
    char[] data = $embed("data/bug1_valid_1x1_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.PNG);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.is_hdr, false);
    test::eq(img.is_iphone_png, false);
    test::@check(img.anim == null);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void bug1_test_png_accepts_valid_signature_and_restores_cursor() @test
{
    char[] data = $embed("data/bug1_valid_1x1_rgb.png");

    ByteReader r;
    r.init(data);
    test::eq(png::test_png(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    char[128] prefixed;
    prefixed[4 : data.len] = data[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(png::test_png(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);
}

// =========================================================================
// BUG-2: src/decoders/png.c3:249-256 has no `return;` at the end of IEND,
// reading the CRC a second time (hitting io::EOF on valid PNGs or looping on trailing bytes),
// and does not reject non-zero IEND chunk length.
// =========================================================================

fn void bug2_iend_trailing_bytes_ignored() @test
{
    char[] data = $embed("data/bug2_valid_1x1_rgb_trailing.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void bug2_iend_nonzero_length_rejected() @test
{
    char[] data = $embed("data/bug2_iend_nonzero_len.png");
    assert_rejected_after_header(data, "IEND with non-zero chunk length");
}

// =========================================================================
// BUG-3: src/decoders/png.c3:346-403 never advances `data` past the 1-byte filter type,
// uses `data[data_iter++]` while slicing `data = data[nk..]` (shifting every scanline and
// panicking OOB when height > nk), and passes `data[:filter_bytes]` to mem::copy(..., nk).
// =========================================================================

fn void bug3_scanline_filters_none_sub_up_paeth_4x4_rgb() @test
{
    char[] data = $embed("data/bug3_filters_4x4_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 4);
    test::eq(img.height, 4);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 48);

    char[48] expected = {
        0x10, 0x20, 0x30,  0x40, 0x50, 0x60,  0x70, 0x80, 0x90,  0xA0, 0xB0, 0xC0,
        0x15, 0x25, 0x35,  0x55, 0x65, 0x75,  0x95, 0xA5, 0xB5,  0xD5, 0xE5, 0xF5,
        0x20, 0x40, 0x60,  0x80, 0xA0, 0xC0,  0xE0, 0x10, 0x30,  0x50, 0x70, 0x90,
        0xFE, 0xDC, 0xBA,  0x98, 0x76, 0x54,  0x32, 0x10, 0x0F,  0x1E, 0x2D, 0x3C,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void bug3_tall_narrow_1x4_gray_no_oob_panic() @test
{
    char[] data = $embed("data/bug3_tall_narrow_1x4_gray.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 4);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x10);
    test::eq(img.data[1], (char) 0x40);
    test::eq(img.data[2], (char) 0x80);
    test::eq(img.data[3], (char) 0xF0);
}

// =========================================================================
// BUG-4: src/decoders/png.c3:382 computes `(prior[k] + cur[k - filter_bytes]) >> 1`
// in 8-bit `char` arithmetic (no C integer promotion in C3), wrapping mod 256 before >> 1
// whenever prior + left >= 256.
// =========================================================================

fn void bug4_avg_filter_sum_ge_256_no_char_overflow() @test
{
    char[] data = $embed("data/bug4_avg_filter_overflow_2x2_gray.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 200);
    test::eq(img.data[1], (char) 220);
    test::eq(img.data[2], (char) 200);
    test::eq(img.data[3], (char) 210);
}

// =========================================================================
// BUG-5 & BUG-15: src/decoders/png.c3:444 evaluates `(cur[0] << 8) | cur[1]`
// on 8-bit `char` (panicking in SAFE_MODE / zeroing high byte), and never sets
// `img.depth = U16`.
// =========================================================================

fn void bug5_16bit_gray_decodes_and_sets_depth_u16() @test
{
    char[] data = $embed("data/bug5_16bit_2x1_gray.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 4);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x1234);
    test::eq(px[1], (ushort) 0xABCD);
}

fn void bug5_16bit_rgb_decodes_and_sets_depth_u16() @test
{
    char[] data = $embed("data/bug5_16bit_1x1_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 6);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x0102);
    test::eq(px[1], (ushort) 0x8090);
    test::eq(px[2], (ushort) 0xFEFF);
}

// =========================================================================
// BUG-6: src/decoders/png.c3:318,328 computes `int n = orig[i] * 4;` in 8-bit `char`
// arithmetic, wrapping all palette indices >= 64 modulo 64.
// =========================================================================

fn void bug6_palette_indices_ge_64_do_not_wrap() @test
{
    char[] data = $embed("data/bug6_palette_idx_ge64_5x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 5);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 15);

    int[5] indices = { 0, 63, 64, 65, 255 };
    for (int k = 0; k < 5; k++)
    {
        int idx = indices[k];
        test::eq(img.data[k * 3 + 0], (char) idx);
        test::eq(img.data[k * 3 + 1], (char) ((idx * 3) & 0xFF));
        test::eq(img.data[k * 3 + 2], (char) ((255 - idx) & 0xFF));
    }
}

// =========================================================================
// BUG-7: src/decoders/png.c3:210 allocates a fresh zeroed array via alloc::new_array_try
// instead of reallocating when multi-IDAT data exceeds idata_limit (4096), wiping prior
// IDAT bytes and leaking the old buffer.
// =========================================================================

fn void bug7_multi_idat_over_4096_preserves_data_without_leak() @test
{
    char[] data = $embed("data/bug7_multi_idat_over_4096.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 64);
    test::eq(img.height, 28);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 64 * 28 * 3);

    // Check pixels spanning chunk 1 (y=0), chunk 2 (y=14), and chunk 3 (y=27)
    int[3] check_rows = { 0, 14, 27 };
    foreach (y : check_rows)
    {
        for (int x = 0; x < 64; x++)
        {
            sz off = ((sz) y * 64 + x) * 3;
            test::eq(img.data[off + 0], (char) ((x * 3 + y) & 0xFF));
            test::eq(img.data[off + 1], (char) ((x + y * 5) & 0xFF));
            test::eq(img.data[off + 2], (char) ((x ^ y) & 0xFF));
        }
    }
}

// =========================================================================
// BUG-8: Non-indexed tRNS crashes on assert(channel == GRAY_ALPHA || channel == RGBA),
// never expands png.out to add the alpha channel, never sets opaque RGBA alpha to 255/65535,
// and indexes DEPTH_SCALE_TABLE by channel.ordinal instead of png.depth.
// =========================================================================

fn void bug8_trns_gray8_expands_to_gray_alpha() @test
{
    char[] data = $embed("data/bug8_trns_gray8_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x42);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0x99);
    test::eq(img.data[3], (char) 0xFF);
}

fn void bug8_trns_gray4_scales_by_depth_not_ordinal() @test
{
    char[] data = $embed("data/bug8_trns_gray4_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x55);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0xAA);
    test::eq(img.data[3], (char) 0xFF);
}

fn void bug8_trns_rgb8_expands_to_rgba_with_opaque_alpha() @test
{
    char[] data = $embed("data/bug8_trns_rgb8_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 8);
    // Pixel 0 matches tRNS key -> alpha 0
    test::eq(img.data[0], (char) 0x10);
    test::eq(img.data[1], (char) 0x20);
    test::eq(img.data[2], (char) 0x30);
    test::eq(img.data[3], (char) 0x00);
    // Pixel 1 does not match -> alpha 255
    test::eq(img.data[4], (char) 0x40);
    test::eq(img.data[5], (char) 0x50);
    test::eq(img.data[6], (char) 0x60);
    test::eq(img.data[7], (char) 0xFF);
}

fn void bug8_trns_rgb16_expands_to_rgba16() @test
{
    char[] data = $embed("data/bug8_trns_rgb16_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 16);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x1122);
    test::eq(px[1], (ushort) 0x3344);
    test::eq(px[2], (ushort) 0x5566);
    test::eq(px[3], (ushort) 0x0000);

    test::eq(px[4], (ushort) 0x7788);
    test::eq(px[5], (ushort) 0x99AA);
    test::eq(px[6], (ushort) 0xBBCC);
    test::eq(px[7], (ushort) 0xFFFF);
}

// =========================================================================
// BUG-9: src/decoders/png.c3:163 has inverted `if (pal_len)` check (rejecting valid tRNS
// after PLTE) and line 169 writes `palette[i * 4 * 3]` instead of `palette[i * 4 + 3]`
// (corrupting RGB entries and overflowing palette[1024] when chunk.len > 85).
// =========================================================================

fn void bug9_trns_indexed_applies_alpha_and_defaults_remaining_to_ff() @test
{
    char[] data = $embed("data/bug9_trns_indexed_4x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 4);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 16);

    char[16] expected = {
        0xFF, 0x00, 0x00, 0x00,
        0x00, 0xFF, 0x00, 0x80,
        0x00, 0x00, 0xFF, 0xFF,
        0xAA, 0xBB, 0xCC, 0xFF,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void bug9_trns_indexed_100_entries_no_palette_overflow() @test
{
    char[] data = $embed("data/bug9_trns_indexed_100entries.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 8);
    // Entry 0: rgb=(0, 0, 255), a=10
    test::eq(img.data[0], (char) 0);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 255);
    test::eq(img.data[3], (char) 10);
    // Entry 99: rgb=(99, 198, 156), a=109
    test::eq(img.data[4], (char) 99);
    test::eq(img.data[5], (char) 198);
    test::eq(img.data[6], (char) 156);
    test::eq(img.data[7], (char) 109);
}

fn void bug9_trns_before_plte_rejected() @test
{
    char[] data = $embed("data/bug9_trns_before_plte.png");
    assert_rejected_after_header(data, "indexed tRNS before PLTE");
}

// =========================================================================
// BUG-10: src/decoders/png.c3:473-513 passes png.expanded[:raw_len] instead of `data`
// on every Adam7 pass, leaks png.out on every pass, and panics on truncated interlaced data.
// =========================================================================

fn void bug10_adam7_interlaced_8x8_rgb_all_7_passes() @test
{
    char[] data = $embed("data/bug10_interlaced_8x8_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);

    for (int y = 0; y < 8; y++)
    {
        for (int x = 0; x < 8; x++)
        {
            sz off = ((sz) y * 8 + x) * 3;
            test::eq(img.data[off + 0], (char) ((x * 31) & 0xFF));
            test::eq(img.data[off + 1], (char) ((y * 31) & 0xFF));
            test::eq(img.data[off + 2], (char) (((x + y) * 17) & 0xFF));
        }
    }
}

fn void bug10_adam7_interlaced_3x3_rgb_skips_empty_passes() @test
{
    char[] data = $embed("data/bug10_interlaced_3x3_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 3);
    test::eq(img.height, 3);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 3 * 3 * 3);

    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            sz off = ((sz) y * 3 + x) * 3;
            test::eq(img.data[off + 0], (char) ((x * 31) & 0xFF));
            test::eq(img.data[off + 1], (char) ((y * 31) & 0xFF));
            test::eq(img.data[off + 2], (char) (((x + y) * 17) & 0xFF));
        }
    }
}

fn void bug10_adam7_interlaced_truncated_rejected_cleanly() @test
{
    char[] data = $embed("data/bug10_interlaced_truncated.png");
    assert_rejected_after_header(data, "truncated Adam7 interlaced IDAT");
}

// =========================================================================
// BUG-11: src/decoders/png.c3:97-136 reads width/height as signed int and never rejects
// negative values (bit 31 set, e.g. -1 or int::min).
// =========================================================================

fn void bug11_negative_height_rejected() @test
{
    char[] data = $embed("data/bug11_dim_neg_height.png");
    assert_invalid_or_large_dims(data, "width=1 height=-1");
}

fn void bug11_negative_width_rejected() @test
{
    char[] data = $embed("data/bug11_dim_neg_width.png");
    assert_invalid_or_large_dims(data, "width=-1 height=1");
}

fn void bug11_int_min_width_negative_height_rejected() @test
{
    char[] data = $embed("data/bug11_dim_int_min_neg1.png");
    assert_invalid_or_large_dims(data, "width=int::min height=-1");
}

// =========================================================================
// BUG-12: Error paths in parse() and create_png_image_raw() leak png.idata,
// png.expanded, and png.out (detected by c3c test leak checking).
// =========================================================================

fn void bug12_truncated_idat_rejected_without_leak() @test
{
    char[] data = $embed("data/bug12_leak_truncated_idat.png");
    assert_rejected_after_header(data, "truncated IDAT payload");
}

fn void bug12_bad_zlib_after_idat_rejected_without_leak() @test
{
    char[] data = $embed("data/bug12_leak_bad_zlib_after_idat.png");
    assert_rejected_after_header(data, "bad zlib header after IDAT");
}

fn void bug12_bad_filter_byte_rejected_without_leak() @test
{
    char[] data = $embed("data/bug12_leak_bad_filter_byte.png");
    assert_rejected_after_header(data, "invalid filter byte 5");
}

fn void bug12_truncated_scanline_rejected_without_leak() @test
{
    char[] data = $embed("data/bug12_leak_truncated_scanline.png");
    assert_rejected_after_header(data, "truncated decompressed scanlines");
}

fn void bug12_truncated_iend_crc_rejected_without_leak() @test
{
    char[] data = $embed("data/bug12_leak_truncated_iend_crc.png");
    assert_rejected_after_header(data, "truncated IEND CRC");
}

// =========================================================================
// BUG-13: src/decoders/png.c3:524-537 panics with invalid slice `input[2 .. 1]`
// when a zlib stream is exactly 6 bytes long.
// =========================================================================

fn void bug13_zlib_6byte_stream_rejected_without_panic() @test
{
    char[] data = $embed("data/bug13_zlib_6bytes.png");
    assert_rejected_after_header(data, "6-byte zlib stream");
}

// =========================================================================
// BUG-14: src/decoders/png.c3:251-254 skips unknown critical chunks and chunks
// appearing before IHDR instead of rejecting them.
// =========================================================================

fn void bug14_unknown_critical_chunk_rejected() @test
{
    char[] data = $embed("data/bug14_unknown_critical_chunk.png");
    assert_rejected_after_header(data, "unknown critical chunk AbCd");
}

fn void bug14_ancillary_chunk_before_ihdr_rejected() @test
{
    char[] data = $embed("data/bug14_chunk_before_ihdr.png");
    assert_rejected_after_header(data, "tEXt chunk before IHDR");
}

// =========================================================================
// BUG-17: PLTE validation gaps: empty 0-byte PLTE, PLTE after IDAT, and
// out-of-range palette pixel indices (>= pal_len).
// =========================================================================

fn void bug17_empty_plte_rejected() @test
{
    char[] data = $embed("data/bug17_empty_plte.png");
    assert_rejected_after_header(data, "empty 0-byte PLTE");
}

fn void bug17_plte_after_idat_rejected() @test
{
    char[] data = $embed("data/bug17_plte_after_idat.png");
    assert_rejected_after_header(data, "PLTE after IDAT");
}

fn void bug17_palette_oob_index_rejected() @test
{
    char[] data = $embed("data/bug17_palette_oob_index.png");
    assert_rejected_after_header(data, "palette pixel index >= pal_len");
}
