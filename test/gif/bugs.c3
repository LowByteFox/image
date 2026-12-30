module test::gif::bugs;

import std::io;
import std::gfx::image;
import std::gfx::image::gif @public;

fn void check_px(Image *img, int x, int y, char r, char g, char b, char a) @local
{
    sz off = ((sz) y * img.width + x) * 4;
    test::eq(img.data[off + 0], r);
    test::eq(img.data[off + 1], g);
    test::eq(img.data[off + 2], b);
    test::eq(img.data[off + 3], a);
}

fn void assert_corrupt_gif(char[] data, String label) @local
{
    Image? res = gif::decode(mem, data);
    if (try img = res)
    {
        img.destroy();
        test::@check(false, "expected CORRUPT_GIF for %s, but succeeded (%dx%d)",
            label, img.width, img.height);
        return;
    }
    if (catch err = res)
    {
        test::eq(err, gif::CORRUPT_GIF);
    }
}

// =========================================================================
// BUG-1: src/decoders/gif.c3:330 checks `if (gif.cur_x >= gif.max_y)` instead of
// `if (gif.cur_x >= gif.max_x)`, causing out-of-bounds panics and row corruption
// on sub-rectangle frames, interlaced frames, and LZW streams with extra pixels.
// =========================================================================

fn void bug1_subrect_frame_no_oob_and_correct_layout() @test
{
    char[] data = $embed("data/bug1_subrect_4x3.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 4);
    test::eq(img.height, 3);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 4 * 3 * 4);

    // Row 0: bg, Red, Green, bg
    check_px(&img, 0, 0, 0x10, 0x20, 0x30, 0xFF);
    check_px(&img, 1, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 2, 0, 0x00, 0xFF, 0x00, 0xFF);
    check_px(&img, 3, 0, 0x10, 0x20, 0x30, 0xFF);

    // Row 1: bg, Blue, Red, bg
    check_px(&img, 0, 1, 0x10, 0x20, 0x30, 0xFF);
    check_px(&img, 1, 1, 0x00, 0x00, 0xFF, 0xFF);
    check_px(&img, 2, 1, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 3, 1, 0x10, 0x20, 0x30, 0xFF);

    // Row 2: all bg
    for (int x = 0; x < 4; x++)
    {
        check_px(&img, x, 2, 0x10, 0x20, 0x30, 0xFF);
    }
}

fn void bug1_interlaced_4x8_no_oob_and_correct_rows() @test
{
    char[] data = $embed("data/bug1_interlaced_4x8.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 4);
    test::eq(img.height, 8);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 4 * 8 * 4);

    char[3][8] pal8 = {
        { 0xFF, 0x00, 0x00 },
        { 0x00, 0xFF, 0x00 },
        { 0x00, 0x00, 0xFF },
        { 0xFF, 0xFF, 0x00 },
        { 0xFF, 0x00, 0xFF },
        { 0x00, 0xFF, 0xFF },
        { 0x80, 0x40, 0x20 },
        { 0xC0, 0xD0, 0xE0 },
    };

    for (int y = 0; y < 8; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            int idx = (y + x) % 8;
            check_px(&img, x, y, pal8[idx][0], pal8[idx][1], pal8[idx][2], 0xFF);
        }
    }
}

fn void bug1_extra_lzw_pixels_clamped_without_oob() @test
{
    char[] data = $embed("data/bug1_extra_lzw_pixels_2x2.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.data.len, 16);

    check_px(&img, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 1, 0, 0x00, 0xFF, 0x00, 0xFF);
    check_px(&img, 0, 1, 0x00, 0x00, 0xFF, 0xFF);
    check_px(&img, 1, 1, 0x10, 0x20, 0x30, 0xFF);
}

// =========================================================================
// BUG-2: src/decoders/gif.c3:81-82 declares `char[4096] suffix` and
// `ushort[4096] prefix` without the +1 sentinel slot, panicking OOB at index
// 4096 as soon as the 12-bit LZW dictionary fills up.
// =========================================================================

fn void bug2_full_lzw_dict_4096_entries_no_oob() @test
{
    char[] data = $embed("data/bug2_full_lzw_dict_4096.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 128);
    test::eq(img.height, 100);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 128 * 100 * 4);

    ulong state = 0x12345678;
    for (int y = 0; y < 100; y++)
    {
        for (int x = 0; x < 128; x++)
        {
            state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
            int idx = (int) ((state >> 16) & 0x0F);
            check_px(
                &img,
                x,
                y,
                (char) ((idx * 17) & 0xFF),
                (char) ((idx * 53 + 11) & 0xFF),
                (char) ((255 - idx * 15) & 0xFF),
                0xFF,
            );
        }
    }
}

// =========================================================================
// BUG-3: src/decoders/gif.c3:321 indexes `gif.color_table[col * 3]` on a
// `char[<3>][]` slice (256 RGB triplets), reading the wrong entry for all
// indices > 0 (and wrapping/overflowing for indices >= 86).
// =========================================================================

fn void bug3_palette_indices_1_to_255_exact_colors() @test
{
    char[] data = $embed("data/bug3_palette_indices_7x1.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 7);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 7 * 4);

    int[7] indices = { 0, 1, 2, 85, 86, 128, 255 };
    for (int x = 0; x < 7; x++)
    {
        int idx = indices[x];
        check_px(
            &img,
            x,
            0,
            (char) idx,
            (char) ((idx * 3) & 0xFF),
            (char) ((255 - idx) & 0xFF),
            0xFF,
        );
    }
}

// =========================================================================
// BUG-4: src/decoders/gif.c3:120 computes `gif.start_y = y * 4` instead of
// `y * gif.line_size`, misplacing every frame with non-zero y offset.
// =========================================================================

fn void bug4_subrect_nonzero_y_offset_placed_at_row_y() @test
{
    char[] data = $embed("data/bug4_subrect_y_offset_4x4.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 4);
    test::eq(img.height, 4);
    test::eq(img.data.len, 4 * 4 * 4);

    // Rows 0 and 1: all background (0x10, 0x20, 0x30)
    for (int y = 0; y < 2; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            check_px(&img, x, y, 0x10, 0x20, 0x30, 0xFF);
        }
    }

    // Row 2: bg, Red, Green, bg
    check_px(&img, 0, 2, 0x10, 0x20, 0x30, 0xFF);
    check_px(&img, 1, 2, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 2, 2, 0x00, 0xFF, 0x00, 0xFF);
    check_px(&img, 3, 2, 0x10, 0x20, 0x30, 0xFF);

    // Row 3: bg, Blue, Red, bg
    check_px(&img, 0, 3, 0x10, 0x20, 0x30, 0xFF);
    check_px(&img, 1, 3, 0x00, 0x00, 0xFF, 0xFF);
    check_px(&img, 2, 3, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 3, 3, 0x10, 0x20, 0x30, 0xFF);
}

// =========================================================================
// BUG-5: src/decoders/gif.c3:381 passes `char[<3>][256] pal` by value into
// parse_colortable(), leaving gif.pal and gif.lpal all-zero (black output).
// =========================================================================

fn void bug5_global_color_table_populated_not_black() @test
{
    char[] data = $embed("data/bug5_gct_2x1.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    check_px(&img, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 1, 0, 0x00, 0xFF, 0x00, 0xFF);
}

fn void bug5_local_color_table_populated_not_black() @test
{
    char[] data = $embed("data/bug5_lct_2x1.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    check_px(&img, 0, 0, 0x12, 0x34, 0x56, 0xFF);
    check_px(&img, 1, 0, 0xFE, 0xDC, 0xBA, 0xFF);
}

// =========================================================================
// BUG-6: src/decoders/gif.c3:110-191 has no `default:` branch in switch(tag),
// silently skipping unknown block introducer bytes instead of returning CORRUPT_GIF.
// =========================================================================

fn void bug6_unknown_block_introducer_99_rejected() @test
{
    char[] data = $embed("data/bug6_unknown_tag_99.gif");
    assert_corrupt_gif(data, "unknown block introducer 0x99");
}

fn void bug6_unknown_block_introducer_00_rejected() @test
{
    char[] data = $embed("data/bug6_unknown_tag_00.gif");
    assert_corrupt_gif(data, "unknown block introducer 0x00");
}

// =========================================================================
// BUG-7: src/decoders/gif.c3:183 omits `break;` when GCE len != 4, so a
// zero-length GCE (0x21 0xF9 0x00) falls into the sub-block skip loop and
// consumes the next 0x2C Image Descriptor as a 44-byte sub-block.
// =========================================================================

fn void bug7_gce_zero_len_does_not_eat_next_descriptor() @test
{
    char[] data = $embed("data/bug7_gce_zero_len.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    check_px(&img, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
}

// =========================================================================
// BUG-9: src/decoders/gif.c3:360 propagates io::EOF from scan_remaining_frames()
// when a valid GIF omits the trailing 0x3B trailer byte.
// =========================================================================

fn void bug9_missing_trailer_single_frame_decodes() @test
{
    char[] data = $embed("data/bug9_missing_trailer_single_frame.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::@check(img.anim == null);
    check_px(&img, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 1, 0, 0x00, 0xFF, 0x00, 0xFF);
}

fn void bug9_missing_trailer_animated_2frames_decodes() @test
{
    char[] data = $embed("data/bug9_missing_trailer_animated_2frames.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    test::eq(img.anim.details().frame_count, 2);

    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.raw[0], (char) 0xFF);
    test::eq(f0.frame.raw[1], (char) 0x00);
    test::eq(f0.frame.raw[2], (char) 0x00);
    test::eq(f0.frame.raw[3], (char) 0xFF);

    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.raw[0], (char) 0x00);
    test::eq(f1.frame.raw[1], (char) 0xFF);
    test::eq(f1.frame.raw[2], (char) 0x00);
    test::eq(f1.frame.raw[3], (char) 0xFF);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);

    img.anim.reset()!!;
    NextFrame replay0 = img.anim.next()!!;
    test::eq(replay0.frame.raw[0], (char) 0xFF);
}

// =========================================================================
// BUG-10: src/decoders/gif.c3:240 overwrites only 0..nentries-1 in gif.lpal
// without clearing remaining entries, leaking stale LCT colors when a later
// frame has a smaller LCT and references an out-of-range palette index.
// =========================================================================

fn void bug10_shrinking_lct_clears_stale_entries() @test
{
    char[] data = $embed("data/bug10_shrinking_lct_stale_entries.gif");
    Image img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    test::eq(img.anim.details().frame_count, 2);

    // Frame 0: 8-entry LCT -> pixel 0 = (0x11, 0x22, 0x33), pixel 1 = idx 5 Magenta
    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.raw[0], (char) 0x11);
    test::eq(f0.frame.raw[1], (char) 0x22);
    test::eq(f0.frame.raw[2], (char) 0x33);
    test::eq(f0.frame.raw[3], (char) 0xFF);
    test::eq(f0.frame.raw[4], (char) 0xFF);
    test::eq(f0.frame.raw[5], (char) 0x00);
    test::eq(f0.frame.raw[6], (char) 0xFF);
    test::eq(f0.frame.raw[7], (char) 0xFF);

    // Frame 1: 2-entry LCT -> pixel 0 = (0xAA, 0xBB, 0xCC), pixel 1 = idx 5 (out of range -> zeroed, not stale Magenta)
    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.raw[0], (char) 0xAA);
    test::eq(f1.frame.raw[1], (char) 0xBB);
    test::eq(f1.frame.raw[2], (char) 0xCC);
    test::eq(f1.frame.raw[3], (char) 0xFF);
    test::eq(f1.frame.raw[4], (char) 0x00);
    test::eq(f1.frame.raw[5], (char) 0x00);
    test::eq(f1.frame.raw[6], (char) 0x00);
    test::eq(f1.frame.raw[7], (char) 0xFF);
}
