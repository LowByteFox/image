module test::gif::color_and_lzw;

import std::io;
import std::gfx::image;
import std::gfx::image::gif @public;

fn void check_px(GfxImage *img, int x, int y, char r, char g, char b, char a) @local
{
    sz off = ((sz) y * img.width + x) * 4;
    test::eq(img.data[off + 0], r);
    test::eq(img.data[off + 1], g);
    test::eq(img.data[off + 2], b);
    test::eq(img.data[off + 3], a);
}

fn void missing_color_table_rejected() @test
{
    char[] data = $embed("data/missing_color_table.gif");
    test::@error(gif::decode(mem, data), gif::MISSING_COLOR_TABLE);
}

fn void no_gct_with_lct_subrect_has_transparent_background() @test
{
    char[] data = $embed("data/no_gct_with_lct_subrect.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    check_px(&img, 0, 0, 0x00, 0x00, 0x00, 0x00);
    check_px(&img, 1, 0, 0xFE, 0xDC, 0xBA, 0xFF);
}

fn void gce_transparency_leaves_transparent_index_zero_alpha() @test
{
    char[] data = $embed("data/gce_transparency_4x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 4);
    test::eq(img.height, 1);
    check_px(&img, 0, 0, 0x10, 0x20, 0x30, 0xFF);
    check_px(&img, 1, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 2, 0, 0x00, 0x00, 0x00, 0x00);
    check_px(&img, 3, 0, 0x00, 0x00, 0xFF, 0xFF);
}

fn void bg_fill_subrect_3x1() @test
{
    char[] data = $embed("data/bg_fill_subrect_3x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 3);
    test::eq(img.height, 1);
    check_px(&img, 0, 0, 0x00, 0x00, 0xFF, 0xFF);
    check_px(&img, 1, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(&img, 2, 0, 0x00, 0x00, 0xFF, 0xFF);
}

fn void lzw_bad_cs_0_rejected() @test
{
    char[] data = $embed("data/lzw_bad_cs_0.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void lzw_bad_cs_1_rejected() @test
{
    char[] data = $embed("data/lzw_bad_cs_1.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void lzw_bad_cs_9_rejected() @test
{
    char[] data = $embed("data/lzw_bad_cs_9.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void lzw_missing_initial_clear_rejected() @test
{
    char[] data = $embed("data/lzw_no_initial_clear.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void lzw_selfref_after_clear_rejected() @test
{
    char[] data = $embed("data/lzw_selfref_after_clear.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void lzw_illegal_code_rejected() @test
{
    char[] data = $embed("data/lzw_illegal_code.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void lzw_kwkwk_self_reference_decodes() @test
{
    char[] data = $embed("data/lzw_kwkwk_10x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 10);
    test::eq(img.height, 1);
    for (int x = 0; x < 6; x++)
    {
        check_px(&img, x, 0, 0xFF, 0x00, 0x00, 0xFF);
    }
    for (int x = 6; x < 10; x++)
    {
        check_px(&img, x, 0, 0x00, 0xFF, 0x00, 0xFF);
    }
}

fn void lzw_midstream_clear_resets_code_width() @test
{
    char[] data = $embed("data/lzw_midstream_clear_32x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 1);

    char[3][4] pal4 = {
        { 0x10, 0x20, 0x30 },
        { 0xFF, 0x00, 0x00 },
        { 0x00, 0xFF, 0x00 },
        { 0x00, 0x00, 0xFF },
    };

    for (int x = 0; x < 32; x++)
    {
        int idx = (x * 7 + 1) % 4;
        check_px(&img, x, 0, pal4[idx][0], pal4[idx][1], pal4[idx][2], 0xFF);
    }
}

fn void lzw_multi_subblock_decodes() @test
{
    char[] data = $embed("data/lzw_multi_subblock_16x16.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 16);
    for (int i = 0; i < 256; i++)
    {
        int idx = (i * 5 + 3) % 256;
        check_px(
            &img,
            i % 16,
            i / 16,
            (char) idx,
            (char) ((idx * 3) & 0xFF),
            (char) ((255 - idx) & 0xFF),
            0xFF,
        );
    }
}

fn void lzw_truncated_subblock_returns_eof() @test
{
    char[] data = $embed("data/lzw_truncated_subblock.gif");
    test::@error(gif::decode(mem, data), io::EOF);
}

fn void interlaced_small_2x3_skips_empty_passes() @test
{
    char[] data = $embed("data/interlaced_small_2x3.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 3);

    char[3][4] pal4 = {
        { 0x10, 0x20, 0x30 },
        { 0xFF, 0x00, 0x00 },
        { 0x00, 0xFF, 0x00 },
        { 0x00, 0x00, 0xFF },
    };

    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 2; x++)
        {
            int idx = (y * 2 + x) % 4;
            check_px(&img, x, y, pal4[idx][0], pal4[idx][1], pal4[idx][2], 0xFF);
        }
    }
}
