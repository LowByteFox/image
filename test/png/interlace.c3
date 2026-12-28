module test::png::interlace;

import std::gfx::image;
import std::gfx::image::png;

fn void adam7_1x1_rgb_single_pass() @test
{
    char[] data = $embed("data/il_1x1_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0xAA);
    test::eq(img.data[1], (char) 0xBB);
    test::eq(img.data[2], (char) 0xCC);
}

fn void adam7_9x9_rgb_crosses_8x8_tile_boundary() @test
{
    char[] data = $embed("data/il_9x9_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 9);
    test::eq(img.height, 9);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 9 * 9 * 3);

    for (int y = 0; y < 9; y++)
    {
        for (int x = 0; x < 9; x++)
        {
            sz off = ((sz) y * 9 + x) * 3;
            test::eq(img.data[off + 0], (char) ((x * 23 + y * 7) & 0xFF));
            test::eq(img.data[off + 1], (char) ((x * 11 + y * 29) & 0xFF));
            test::eq(img.data[off + 2], (char) (((x ^ y) * 19 + 5) & 0xFF));
        }
    }
}

fn void adam7_9x5_gray1_subbyte_packing_per_pass() @test
{
    char[] data = $embed("data/il_9x5_gray1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 9);
    test::eq(img.height, 5);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.data.len, 45);

    for (int y = 0; y < 5; y++)
    {
        for (int x = 0; x < 9; x++)
        {
            char expected = ((x * 3 + y * 5) & 1) ? 0xFF : 0x00;
            test::eq(img.data[(sz) y * 9 + x], expected);
        }
    }
}

fn void adam7_5x5_indexed4_palette_expansion() @test
{
    char[] data = $embed("data/il_5x5_idx4.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 5);
    test::eq(img.height, 5);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 5 * 5 * 3);

    for (int y = 0; y < 5; y++)
    {
        for (int x = 0; x < 5; x++)
        {
            int idx = (x + y * 3) & 0xF;
            sz off = ((sz) y * 5 + x) * 3;
            test::eq(img.data[off + 0], (char) (idx * 17));
            test::eq(img.data[off + 1], (char) (255 - idx * 17));
            test::eq(img.data[off + 2], (char) ((idx * 31) & 0xFF));
        }
    }
}

fn void adam7_5x5_rgba16_preserves_depth_u16() @test
{
    char[] data = $embed("data/il_5x5_rgba16.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 5);
    test::eq(img.height, 5);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 5 * 5 * 8);

    ushort *px = (ushort*) img.data.ptr;
    for (int y = 0; y < 5; y++)
    {
        for (int x = 0; x < 5; x++)
        {
            sz off = ((sz) y * 5 + x) * 4;
            test::eq(px[off + 0], (ushort) (((x + 1) * 0x1111) & 0xFFFF));
            test::eq(px[off + 1], (ushort) (((y + 1) * 0x2222) & 0xFFFF));
            test::eq(px[off + 2], (ushort) (((x + y + 1) * 0x0505) & 0xFFFF));
            test::eq(px[off + 3], (ushort) (((x + y) & 1) == 0 ? 0xFFFF : 0x8000));
        }
    }
}

fn void adam7_5x5_rgb8_with_trns() @test
{
    char[] data = $embed("data/il_5x5_rgb8_trns.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 5);
    test::eq(img.height, 5);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 5 * 5 * 4);

    for (int y = 0; y < 5; y++)
    {
        for (int x = 0; x < 5; x++)
        {
            char r = (char) ((x * 23 + y * 7) & 0xFF);
            char g = (char) ((x * 11 + y * 29) & 0xFF);
            char b = (char) (((x ^ y) * 19 + 5) & 0xFF);
            char a = (r == 0 && g == 0 && b == 5) ? 0x00 : 0xFF;
            sz off = ((sz) y * 5 + x) * 4;
            test::eq(img.data[off + 0], r);
            test::eq(img.data[off + 1], g);
            test::eq(img.data[off + 2], b);
            test::eq(img.data[off + 3], a);
        }
    }
}
