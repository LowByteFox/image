module test::jpg::dimensions;

import std::gfx::image;
import std::gfx::image::jpg @public;

fn void zero_width_returns_invalid_dimensions() @test
{
    char[] data = $embed("data/dim_zero_width.jpg");
    test::@error(jpg::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_height_returns_invalid_dimensions() @test
{
    char[] data = $embed("data/dim_zero_height.jpg");
    test::@error(jpg::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void valid_1x1_gray() @test
{
    char[] data = $embed("data/valid_1x1_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.data.len, 1);
    test::eq(img.data[0], (char) 180);
}

fn void valid_16x8_gray_two_horizontal_blocks() @test
{
    char[] data = $embed("data/valid_16x8_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data.len, 16 * 8);

    // Left 8x8 block = 64, Right 8x8 block = 200
    test::eq(img.data[0], (char) 64);
    test::eq(img.data[7], (char) 64);
    test::eq(img.data[8], (char) 200);
    test::eq(img.data[15], (char) 200);
    test::eq(img.data[7 * 16 + 0], (char) 64);
    test::eq(img.data[7 * 16 + 15], (char) 200);
}

fn void valid_16x16_gray_four_quadrants() @test
{
    char[] data = $embed("data/valid_16x16_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data.len, 16 * 16);

    test::eq(img.data[0 * 16 + 0], (char) 32);
    test::eq(img.data[0 * 16 + 12], (char) 96);
    test::eq(img.data[12 * 16 + 0], (char) 160);
    test::eq(img.data[12 * 16 + 12], (char) 224);
}

fn void odd_3x5_ycbcr420_single_partial_mcu() @test
{
    char[] data = $embed("data/valid_3x5_ycbcr420.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 3);
    test::eq(img.height, 5);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.data.len, 3 * 5 * 3);

    // Every pixel should be YCbCr(200, 100, 160) -> (245, 187, 150)
    for (sz i = 0; i < 15; i++)
    {
        test::eq(img.data[i * 3 + 0], (char) 245);
        test::eq(img.data[i * 3 + 1], (char) 187);
        test::eq(img.data[i * 3 + 2], (char) 150);
    }
}

fn void odd_17x13_ycbcr420_crosses_mcu_boundary() @test
{
    char[] data = $embed("data/valid_17x13_ycbcr420.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 17);
    test::eq(img.height, 13);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 17 * 13 * 3);

    // Left MCU (x = 0..15): neutral gray 200
    test::eq(img.data[0], (char) 200);
    test::eq(img.data[1], (char) 200);
    test::eq(img.data[2], (char) 200);
    test::eq(img.data[(12 * 17 + 15) * 3 + 0], (char) 200);

    // Right MCU (x = 16): neutral gray 80
    test::eq(img.data[16 * 3 + 0], (char) 80);
    test::eq(img.data[16 * 3 + 1], (char) 80);
    test::eq(img.data[16 * 3 + 2], (char) 80);
    test::eq(img.data[(12 * 17 + 16) * 3 + 0], (char) 80);
}
