module test::png::dimensions;

import std::gfx::image;
import std::gfx::image::png @public;

fn void zero_width_rejected() @test
{
    char[] data = $embed("data/dim_width_zero.png");
    test::@error(png::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_height_rejected() @test
{
    char[] data = $embed("data/dim_height_zero.png");
    test::@error(png::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_both_rejected() @test
{
    char[] data = $embed("data/dim_both_zero.png");
    test::@error(png::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void width_over_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_width_over_max.png");
    test::@error(png::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void height_over_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_height_over_max.png");
    test::@error(png::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void rgba_over_1gib_cap_rejected() @test
{
    char[] data = $embed("data/dim_rgba_over_1gib_cap.png");
    test::@error(png::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void indexed_over_1gib_cap_rejected() @test
{
    char[] data = $embed("data/dim_indexed_over_1gib_cap.png");
    test::@error(png::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void odd_7x3_gray8_decodes_accurately() @test
{
    char[] data = $embed("data/dim_odd_7x3_gray8.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 7);
    test::eq(img.height, 3);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data.len, 21);

    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 7; x++)
        {
            test::eq(img.data[(sz) y * 7 + x], (char) (((y * 7 + x) * 11) & 0xFF));
        }
    }
}
