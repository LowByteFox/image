module test::png::color_depth;

import std::gfx::image;
import std::gfx::image::png;

// =========================================================================
// Invalid depths & color types
// =========================================================================

fn void depth_0_rejected() @test
{
    char[] data = $embed("data/cd_depth_0.png");
    test::@error(png::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void depth_3_rejected() @test
{
    char[] data = $embed("data/cd_depth_3.png");
    test::@error(png::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void depth_32_rejected() @test
{
    char[] data = $embed("data/cd_depth_32.png");
    test::@error(png::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void color_type_1_rejected() @test
{
    char[] data = $embed("data/cd_color_1.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void color_type_5_rejected() @test
{
    char[] data = $embed("data/cd_color_5.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void color_type_7_rejected() @test
{
    char[] data = $embed("data/cd_color_7.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void indexed_depth_16_rejected() @test
{
    char[] data = $embed("data/cd_indexed_depth16.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void rgb_depth_4_rejected() @test
{
    char[] data = $embed("data/cd_rgb_depth4.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void gray_alpha_depth_4_rejected() @test
{
    char[] data = $embed("data/cd_ga_depth4.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void rgba_depth_4_rejected() @test
{
    char[] data = $embed("data/cd_rgba_depth4.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

// =========================================================================
// All 15 valid PNG (color, depth) combinations
// =========================================================================

fn void gray_1bit_9x2_ignores_trailing_padding_bits() @test
{
    char[] data = $embed("data/cd_gray1_9x2.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 9);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.data.len, 18);

    char[18] expected = {
        0xFF, 0x00, 0xFF, 0xFF, 0x00, 0x00, 0xFF, 0x00, 0xFF,
        0x00, 0xFF, 0x00, 0x00, 0xFF, 0xFF, 0x00, 0xFF, 0x00,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void gray_2bit_5x2_scales_to_00_55_aa_ff() @test
{
    char[] data = $embed("data/cd_gray2_5x2.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 5);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.data.len, 10);

    char[10] expected = {
        0x00, 0x55, 0xAA, 0xFF, 0xAA,
        0xFF, 0xAA, 0x55, 0x00, 0x55,
    };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void gray_4bit_3x2_scales_by_0x11_and_ignores_odd_nibble() @test
{
    char[] data = $embed("data/cd_gray4_3x2.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 3);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.data.len, 6);

    char[6] expected = { 0x00, 0xFF, 0x77, 0xAA, 0x55, 0x33 };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void gray_8bit_3x1() @test
{
    char[] data = $embed("data/cd_gray8_3x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0x7F);
    test::eq(img.data[2], (char) 0xFF);
}

fn void gray_16bit_2x2() @test
{
    char[] data = $embed("data/cd_gray16_2x2.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 8);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x0000);
    test::eq(px[1], (ushort) 0x1234);
    test::eq(px[2], (ushort) 0x8001);
    test::eq(px[3], (ushort) 0xFFFF);
}

fn void rgb_8bit_2x1() @test
{
    char[] data = $embed("data/cd_rgb8_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.data.len, 6);
    test::eq(img.data[0], (char) 10);
    test::eq(img.data[1], (char) 20);
    test::eq(img.data[2], (char) 30);
    test::eq(img.data[3], (char) 200);
    test::eq(img.data[4], (char) 210);
    test::eq(img.data[5], (char) 220);
}

fn void rgb_16bit_2x1() @test
{
    char[] data = $embed("data/cd_rgb16_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 12);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x0102);
    test::eq(px[1], (ushort) 0x0304);
    test::eq(px[2], (ushort) 0x0506);
    test::eq(px[3], (ushort) 0xF0F1);
    test::eq(px[4], (ushort) 0xF2F3);
    test::eq(px[5], (ushort) 0xF4F5);
}

fn void gray_alpha_8bit_2x1() @test
{
    char[] data = $embed("data/cd_ga8_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x10);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0xFE);
    test::eq(img.data[3], (char) 0x80);
}

fn void gray_alpha_16bit_2x1() @test
{
    char[] data = $embed("data/cd_ga16_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 8);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x1111);
    test::eq(px[1], (ushort) 0x0000);
    test::eq(px[2], (ushort) 0xEEEE);
    test::eq(px[3], (ushort) 0x8000);
}

fn void rgba_8bit_2x1() @test
{
    char[] data = $embed("data/cd_rgba8_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.depth, image::Depth.U8);
    test::eq(img.data.len, 8);
    test::eq(img.data[0], (char) 0xFF);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0x80);
    test::eq(img.data[3], (char) 0x40);
    test::eq(img.data[4], (char) 0x10);
    test::eq(img.data[5], (char) 0x20);
    test::eq(img.data[6], (char) 0x30);
    test::eq(img.data[7], (char) 0x00);
}

fn void rgba_16bit_2x1() @test
{
    char[] data = $embed("data/cd_rgba16_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 16);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0x1001);
    test::eq(px[1], (ushort) 0x2002);
    test::eq(px[2], (ushort) 0x3003);
    test::eq(px[3], (ushort) 0x4004);
    test::eq(px[4], (ushort) 0xA00A);
    test::eq(px[5], (ushort) 0xB00B);
    test::eq(px[6], (ushort) 0xC00C);
    test::eq(px[7], (ushort) 0x0000);
}

fn void indexed_1bit_3x1() @test
{
    char[] data = $embed("data/cd_idx1_3x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 9);
    int[3] idxs = { 0, 1, 0 };
    for (int k = 0; k < 3; k++)
    {
        int i = idxs[k];
        test::eq(img.data[k * 3 + 0], (char) (i * 17));
        test::eq(img.data[k * 3 + 1], (char) (255 - i * 17));
        test::eq(img.data[k * 3 + 2], (char) ((i * 31) & 0xFF));
    }
}

fn void indexed_2bit_5x1() @test
{
    char[] data = $embed("data/cd_idx2_5x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 15);
    int[5] idxs = { 0, 1, 2, 3, 2 };
    for (int k = 0; k < 5; k++)
    {
        int i = idxs[k];
        test::eq(img.data[k * 3 + 0], (char) (i * 17));
        test::eq(img.data[k * 3 + 1], (char) (255 - i * 17));
        test::eq(img.data[k * 3 + 2], (char) ((i * 31) & 0xFF));
    }
}

fn void indexed_4bit_3x1() @test
{
    char[] data = $embed("data/cd_idx4_3x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 9);
    int[3] idxs = { 1, 10, 15 };
    for (int k = 0; k < 3; k++)
    {
        int i = idxs[k];
        test::eq(img.data[k * 3 + 0], (char) (i * 17));
        test::eq(img.data[k * 3 + 1], (char) (255 - i * 17));
        test::eq(img.data[k * 3 + 2], (char) ((i * 31) & 0xFF));
    }
}

fn void indexed_8bit_3x1() @test
{
    char[] data = $embed("data/cd_idx8_3x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 9);
    int[3] idxs = { 0, 7, 15 };
    for (int k = 0; k < 3; k++)
    {
        int i = idxs[k];
        test::eq(img.data[k * 3 + 0], (char) (i * 17));
        test::eq(img.data[k * 3 + 1], (char) (255 - i * 17));
        test::eq(img.data[k * 3 + 2], (char) ((i * 31) & 0xFF));
    }
}

// =========================================================================
// PLTE & tRNS edge cases
// =========================================================================

fn void plte_not_divisible_by_3_rejected() @test
{
    char[] data = $embed("data/cd_plte_not_div3.png");
    test::@error(png::decode(mem, data), png::INVALID_PLTE);
}

fn void plte_over_256_entries_rejected() @test
{
    char[] data = $embed("data/cd_plte_too_large_771.png");
    test::@error(png::decode(mem, data), png::INVALID_PLTE);
}

fn void indexed_missing_plte_rejected() @test
{
    char[] data = $embed("data/cd_idx_missing_plte.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void rgb8_with_optional_plte_accepted() @test
{
    char[] data = $embed("data/cd_rgb8_with_optional_plte.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void trns_gray1_scales_and_sets_alpha() @test
{
    char[] data = $embed("data/cd_trns_gray1_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0xFF);
    test::eq(img.data[2], (char) 0xFF);
    test::eq(img.data[3], (char) 0x00);
}

fn void trns_gray2_scales_and_sets_alpha() @test
{
    char[] data = $embed("data/cd_trns_gray2_4x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.data.len, 8);
    char[8] expected = { 0x00, 0xFF, 0x55, 0xFF, 0xAA, 0x00, 0xFF, 0xFF };
    for (sz i = 0; i < expected.len; i++)
    {
        test::eq(img.data[i], expected[i]);
    }
}

fn void trns_gray16_expands_to_gray_alpha16() @test
{
    char[] data = $embed("data/cd_trns_gray16_2x1.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 8);

    ushort *px = (ushort*) img.data.ptr;
    test::eq(px[0], (ushort) 0xBEEF);
    test::eq(px[1], (ushort) 0x0000);
    test::eq(px[2], (ushort) 0x1234);
    test::eq(px[3], (ushort) 0xFFFF);
}

fn void trns_on_rgba_rejected() @test
{
    char[] data = $embed("data/cd_trns_on_rgba.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void trns_on_gray_alpha_rejected() @test
{
    char[] data = $embed("data/cd_trns_on_ga.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void trns_gray_bad_length_rejected() @test
{
    char[] data = $embed("data/cd_trns_gray_bad_len.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void trns_rgb_bad_length_rejected() @test
{
    char[] data = $embed("data/cd_trns_rgb_bad_len.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void trns_indexed_exceeding_plte_len_rejected() @test
{
    char[] data = $embed("data/cd_trns_idx_too_many.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void trns_after_idat_rejected() @test
{
    char[] data = $embed("data/cd_trns_after_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}
