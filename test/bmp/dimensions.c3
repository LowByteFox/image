module test::bmp::dimensions;

import std::gfx::image;
import std::gfx::image::bmp;

fn void zero_width_rejected() @test
{
    char[] data = $embed("data/dim_width_zero.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void negative_width_rejected() @test
{
    char[] data = $embed("data/dim_width_neg1.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void int_min_width_rejected() @test
{
    char[] data = $embed("data/dim_width_int_min.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void width_exceeding_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_width_over_max.bmp");
    test::@error(bmp::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void zero_height_rejected() @test
{
    char[] data = $embed("data/dim_height_zero.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void height_exceeding_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_height_over_max.bmp");
    test::@error(bmp::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void negative_height_exceeding_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_height_neg_over_max.bmp");
    test::@error(bmp::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void int_min_height_rejected_before_abs() @test
{
    char[] data = $embed("data/dim_height_int_min.bmp");
    test::@error(bmp::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void os2_zero_width_rejected() @test
{
    char[] data = $embed("data/dim_os2_zero.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void max_dimensions_product_returns_out_of_memory() @test
{
    // 16777216 x 16777216 x 3 = 768 TiB passes MAX_DIMENSIONS check and fails allocation.
    char[] data = $embed("data/dim_max_product_oom.bmp");
    test::@error(bmp::decode(mem, data), mem::OUT_OF_MEMORY);
}

fn void positive_height_bottom_up_vertical_flip() @test
{
    char[] data = $embed("data/dim_bottom_up_2x2_24bpp.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.RGB);

    // Row 0 (flipped from file row 1): Blue, White
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0xFF);

    test::eq(img.data[3], (char) 0xFF);
    test::eq(img.data[4], (char) 0xFF);
    test::eq(img.data[5], (char) 0xFF);

    // Row 1 (flipped from file row 0): Red, Green
    test::eq(img.data[6], (char) 0xFF);
    test::eq(img.data[7], (char) 0x00);
    test::eq(img.data[8], (char) 0x00);

    test::eq(img.data[9], (char) 0x00);
    test::eq(img.data[10], (char) 0xFF);
    test::eq(img.data[11], (char) 0x00);
}

fn void negative_height_top_down_no_flip() @test
{
    char[] data = $embed("data/dim_top_down_2x2_24bpp.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.RGB);

    // Row 0 (unflipped file row 0): Red, Green
    test::eq(img.data[0], (char) 0xFF);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0x00);

    test::eq(img.data[3], (char) 0x00);
    test::eq(img.data[4], (char) 0xFF);
    test::eq(img.data[5], (char) 0x00);

    // Row 1 (unflipped file row 1): Blue, White
    test::eq(img.data[6], (char) 0x00);
    test::eq(img.data[7], (char) 0x00);
    test::eq(img.data[8], (char) 0xFF);

    test::eq(img.data[9], (char) 0xFF);
    test::eq(img.data[10], (char) 0xFF);
    test::eq(img.data[11], (char) 0xFF);
}
