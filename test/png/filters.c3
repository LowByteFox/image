module test::png::filters;

import std::gfx::image;
import std::gfx::image::png;

fn void verify_row0_rgb(char[] data) @local
{
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 4);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 12);

    char[12] expected = {
        0x10, 0x20, 0x30,
        0x50, 0x60, 0x70,
        0xD0, 0xE0, 0xF0,
        0x05, 0xFA, 0x80,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void first_row_filter_none() @test
{
    verify_row0_rgb($embed("data/flt_row0_none_4x1_rgb.png"));
}

fn void first_row_filter_sub() @test
{
    verify_row0_rgb($embed("data/flt_row0_sub_4x1_rgb.png"));
}

fn void first_row_filter_up() @test
{
    verify_row0_rgb($embed("data/flt_row0_up_4x1_rgb.png"));
}

fn void first_row_filter_avg_first() @test
{
    verify_row0_rgb($embed("data/flt_row0_avg_4x1_rgb.png"));
}

fn void first_row_filter_paeth() @test
{
    verify_row0_rgb($embed("data/flt_row0_paeth_4x1_rgb.png"));
}

fn void multirow_16bit_rgb_all_5_filters() @test
{
    char[] data = $embed("data/flt_16bit_all5_3x5_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 3);
    test::eq(img.height, 5);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 3 * 5 * 6);

    ushort *px = (ushort*) img.data.ptr;
    for (int y = 0; y < 5; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            sz off = ((sz) y * 3 + x) * 3;
            test::eq(px[off + 0], (ushort) ((y * 10000 + x * 1234) & 0xFFFF));
            test::eq(px[off + 1], (ushort) ((65535 - y * 7000 - x * 2000) & 0xFFFF));
            test::eq(px[off + 2], (ushort) (((x + 1) * (y + 2) * 3000) & 0xFFFF));
        }
    }
}

fn void multirow_rgba_all_5_filters_high_avg_and_paeth_ties() @test
{
    char[] data = $embed("data/flt_rgba_all5_4x5.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 4);
    test::eq(img.height, 5);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 80);

    char[80] expected = {
        250, 240, 230, 220,  255, 250, 245, 240,  10, 20, 30, 40,    100, 100, 100, 100,
        250, 240, 230, 220,  250, 240, 230, 220,  255, 255, 255, 255, 0, 0, 0, 255,
        128, 128, 128, 128,  200, 200, 200, 200,  200, 200, 200, 200, 255, 127, 63, 31,
        255, 254, 253, 252,  255, 254, 253, 252,  254, 253, 252, 251, 1, 2, 3, 4,
        100, 150, 200, 250,  100, 150, 200, 250,  200, 150, 100, 50,  50, 50, 50, 50,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void invalid_filter_byte_255_rejected() @test
{
    char[] data = $embed("data/flt_invalid_255.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}
