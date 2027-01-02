module test::gif::dimensions;

import std::gfx::image;
import std::gfx::image::gif @public;

fn void zero_width_returns_invalid_dimensions() @test
{
    char[] data = $embed("data/dim_zero_width.gif");
    test::@error(gif::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_height_returns_invalid_dimensions() @test
{
    char[] data = $embed("data/dim_zero_height.gif");
    test::@error(gif::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void descriptor_oob_x_returns_corrupt_gif() @test
{
    char[] data = $embed("data/desc_oob_x.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void descriptor_oob_y_returns_corrupt_gif() @test
{
    char[] data = $embed("data/desc_oob_y.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void descriptor_zero_width_preserves_background() @test
{
    char[] data = $embed("data/desc_zero_w.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.data.len, 16);

    for (int i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 4 + 0], (char) 0x00);
        test::eq(img.data[i * 4 + 1], (char) 0xFF);
        test::eq(img.data[i * 4 + 2], (char) 0x00);
        test::eq(img.data[i * 4 + 3], (char) 0xFF);
    }
}

fn void descriptor_zero_height_preserves_background() @test
{
    char[] data = $embed("data/desc_zero_h.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.data.len, 16);

    for (int i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 4 + 0], (char) 0x00);
        test::eq(img.data[i * 4 + 1], (char) 0x00);
        test::eq(img.data[i * 4 + 2], (char) 0xFF);
        test::eq(img.data[i * 4 + 3], (char) 0xFF);
    }
}

fn void odd_dimensions_3x5() @test
{
    char[] data = $embed("data/valid_odd_3x5.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 3);
    test::eq(img.height, 5);
    test::eq(img.data.len, 3 * 5 * 4);

    char[3][4] pal4 = {
        { 0x10, 0x20, 0x30 },
        { 0xFF, 0x00, 0x00 },
        { 0x00, 0xFF, 0x00 },
        { 0x00, 0x00, 0xFF },
    };

    for (int y = 0; y < 5; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            int idx = (y * 3 + x) % 4;
            sz off = ((sz) y * 3 + x) * 4;
            test::eq(img.data[off + 0], pal4[idx][0]);
            test::eq(img.data[off + 1], pal4[idx][1]);
            test::eq(img.data[off + 2], pal4[idx][2]);
            test::eq(img.data[off + 3], (char) 0xFF);
        }
    }
}
