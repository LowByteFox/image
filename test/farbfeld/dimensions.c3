module test::farbfeld::dimensions;

import std::gfx::image;
import std::gfx::image::ff @public;

fn void verify_pattern(GfxImage *img, int w, int h) @local
{
    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    test::eq(img.width, w);
    test::eq(img.height, h);
    test::eq(img.data.len, (sz) w * h * 8);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    for (int y = 0; y < h; y++)
    {
        for (int x = 0; x < w; x++)
        {
            sz idx = (sz) y * w + x;
            ushort exp_r = (ushort) ((x * 0x0101 + y * 0x1000 + 0x0011) & 0xFFFF);
            ushort exp_g = (ushort) ((x * 0x0203 + y * 0x0507 + 0x1234) & 0xFFFF);
            ushort exp_b = (ushort) ((x * 0x0705 + y * 0x0302 + 0x8001) & 0xFFFF);
            ushort exp_a = (ushort) ((0xFFFF - ((y * w + x) * 0x0103)) & 0xFFFF);

            test::eq(px[idx][0], exp_r);
            test::eq(px[idx][1], exp_g);
            test::eq(px[idx][2], exp_b);
            test::eq(px[idx][3], exp_a);
        }
    }
}

fn void zero_width_rejected() @test
{
    char[] data = $embed("data/dim_width_zero.ff");
    test::@error(ff::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_height_rejected() @test
{
    char[] data = $embed("data/dim_height_zero.ff");
    test::@error(ff::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_both_rejected() @test
{
    char[] data = $embed("data/dim_both_zero.ff");
    test::@error(ff::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void width_over_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_width_over_max.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void height_over_max_dimensions_rejected() @test
{
    char[] data = $embed("data/dim_height_over_max.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void width_int_max_rejected() @test
{
    char[] data = $embed("data/dim_width_i32_max.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void height_int_max_rejected() @test
{
    char[] data = $embed("data/dim_height_i32_max.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void max_dimensions_product_returns_out_of_memory() @test
{
    // 16777216 x 16777216 x 4 x 2 = 2 PiB passes MAX_DIMENSIONS check and fails allocation cleanly.
    char[] data = $embed("data/dim_max_product_oom.ff");
    test::@error(ff::decode(mem, data), mem::OUT_OF_MEMORY);
}

fn void rectangular_3x2_row_major_order() @test
{
    char[] data = $embed("data/dim_3x2.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    verify_pattern(&img, 3, 2);
}

fn void rectangular_2x3_row_major_order() @test
{
    char[] data = $embed("data/dim_2x3.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    verify_pattern(&img, 2, 3);
}

fn void single_row_5x1_decodes() @test
{
    char[] data = $embed("data/dim_5x1.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    verify_pattern(&img, 5, 1);
}

fn void single_column_1x5_decodes() @test
{
    char[] data = $embed("data/dim_1x5.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    verify_pattern(&img, 1, 5);
}

fn void odd_7x3_decodes_without_padding_or_flip() @test
{
    char[] data = $embed("data/dim_7x3.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    verify_pattern(&img, 7, 3);
}

fn void larger_32x16_decodes() @test
{
    char[] data = $embed("data/dim_32x16.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    verify_pattern(&img, 32, 16);
}
