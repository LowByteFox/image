module test::png::iphone;

import std::gfx::image;
import std::gfx::image::png;

fn void assert_rejected_after_header(char[] data, String label) @local
{
    Image? res = png::decode(mem, data);
    if (try img = res)
    {
        alloc::free(mem, img.data);
        test::@check(false, "expected decode error for %s, but succeeded", label);
        return;
    }
    if (catch err = res)
    {
        test::@check(err != png::NOT_PNG,
            "expected %s to fail past signature check, but got NOT_PNG", label);
    }
}

// =========================================================================
// Apple CgBI PNGs: raw deflate (no zlib header/Adler-32), BGR->RGB swap,
// alpha unpremultiplication for RGBA, and Image.info.is_iphone_png = true.
// =========================================================================

fn void cgbi_rgb8_swaps_bgr_to_rgb_and_sets_flag() @test
{
    char[] data = $embed("data/cgbi_rgb8_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.PNG);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.is_iphone_png, true);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.data.len, 6);

    // Pixel 0: stored BGR (0x30, 0x20, 0x10) -> RGB (0x10, 0x20, 0x30)
    test::eq(img.data[0], (char) 0x10);
    test::eq(img.data[1], (char) 0x20);
    test::eq(img.data[2], (char) 0x30);
    // Pixel 1: stored BGR (0xAA, 0xBB, 0xCC) -> RGB (0xCC, 0xBB, 0xAA)
    test::eq(img.data[3], (char) 0xCC);
    test::eq(img.data[4], (char) 0xBB);
    test::eq(img.data[5], (char) 0xAA);
}

fn void cgbi_rgba8_swaps_bgra_unpremultiplies_and_handles_zero_alpha() @test
{
    char[] data = $embed("data/cgbi_rgba8_4x1_unpremultiply.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.width, 4);
    test::eq(img.height, 1);
    test::eq(img.is_iphone_png, true);
    test::eq(img.data.len, 16);

    char[16] expected = {
        0x10, 0x20, 0x30, 0xFF, // a=255
        180,  120,  60,   85,   // a=85: (60,40,20) * 255 / 85
        250,  125,  50,   51,   // a=51: (50,25,10) * 255 / 51
        0,    0,    0,    0,    // a=0: no divide by zero
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void cgbi_rgba8_filtered_scanlines_de_iphoned_after_unfiltering() @test
{
    char[] data = $embed("data/cgbi_rgba8_2x2_filtered.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.is_iphone_png, true);
    test::eq(img.data.len, 16);

    char[16] expected = {
        180,  120,  60,   85,   0x10, 0x20, 0x30, 0xFF,
        250,  125,  50,   51,   0,    0,    0,    0,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void cgbi_after_ihdr_rejected() @test
{
    char[] data = $embed("data/cgbi_after_ihdr.png");
    assert_rejected_after_header(data, "CgBI chunk appearing after IHDR");
}

fn void cgbi_bad_crc_rejected() @test
{
    char[] data = $embed("data/cgbi_bad_crc.png");
    assert_rejected_after_header(data, "CgBI chunk with corrupted CRC-32");
}
