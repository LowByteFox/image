module test::bmp::stride_padding;

import std::io;
import std::gfx::image;
import std::gfx::image::bmp;

fn void assert_24bpp_pattern(char[] data, int w, int h) @local
{
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, w);
    test::eq(img.height, h);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, (sz) w * h * 3);

    for (int y = 0; y < h; y++)
    {
        for (int x = 0; x < w; x++)
        {
            sz idx = ((sz) y * w + x) * 3;
            char exp_r = (char) ((x * 37 + y * 73 + 11) & 0xFF);
            char exp_g = (char) ((x * 53 + y * 29 + 22) & 0xFF);
            char exp_b = (char) ((x * 19 + y * 97 + 33) & 0xFF);
            test::eq(img.data[idx + 0], exp_r);
            test::eq(img.data[idx + 1], exp_g);
            test::eq(img.data[idx + 2], exp_b);
        }
    }
}

fn void pad_24bpp_width1_pad1() @test
{
    char[] data = $embed("data/pad_24bpp_w1_pad1.bmp");
    assert_24bpp_pattern(data, 1, 2);
}

fn void pad_24bpp_width2_pad2() @test
{
    char[] data = $embed("data/pad_24bpp_w2_pad2.bmp");
    assert_24bpp_pattern(data, 2, 2);
}

fn void pad_24bpp_width3_pad3() @test
{
    char[] data = $embed("data/pad_24bpp_w3_pad3.bmp");
    assert_24bpp_pattern(data, 3, 2);
}

fn void pad_24bpp_width4_pad0() @test
{
    char[] data = $embed("data/pad_24bpp_w4_pad0.bmp");
    assert_24bpp_pattern(data, 4, 2);
}

fn void truncated_row_padding_returns_invalid_position() @test
{
    char[] data = $embed("data/pad_24bpp_w1_trunc_pad.bmp");
    test::@error(bmp::decode(mem, data), io::INVALID_POSITION);
}

fn void truncated_pixel_byte_returns_eof() @test
{
    char[] data = $embed("data/pad_24bpp_w1_trunc_pixel.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void pad_16bpp_width1_pad2() @test
{
    char[] data = $embed("data/pad_16bpp_w1_pad2.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.RGB);

    // Row 0: Red, Row 1: Green
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);

    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[5], (char) 0);
}

fn void pad_16bpp_width2_pad0() @test
{
    char[] data = $embed("data/pad_16bpp_w2_pad0.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.channel, image::Channel.RGB);

    // Row 0: Red, Green; Row 1: Blue, White
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);

    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[5], (char) 0);

    test::eq(img.data[6], (char) 0);
    test::eq(img.data[7], (char) 0);
    test::eq(img.data[8], (char) 255);

    test::eq(img.data[9], (char) 255);
    test::eq(img.data[10], (char) 255);
    test::eq(img.data[11], (char) 255);
}

fn void pad_1bpp_width1_pad3() @test
{
    char[] data = $embed("data/pad_1bpp_w1_pad3.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 2);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);

    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 0);
    test::eq(img.data[5], (char) 0);
}

fn void pad_1bpp_width8_byte_boundary() @test
{
    char[] data = $embed("data/pad_1bpp_w8_pad3.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // 0xA5 = 1010_0101
    char[8] bits = { 1, 0, 1, 0, 0, 1, 0, 1 };
    test::eq(img.width, 8);
    test::eq(img.height, 1);
    for (int i = 0; i < 8; i++)
    {
        char exp_r = bits[i] ? 255 : 0;
        test::eq(img.data[i * 3 + 0], exp_r);
        test::eq(img.data[i * 3 + 1], (char) 0);
        test::eq(img.data[i * 3 + 2], (char) 0);
    }
}

fn void pad_1bpp_width9_crosses_byte_boundary() @test
{
    char[] data = $embed("data/pad_1bpp_w9_pad2.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    char[9] bits = { 1, 0, 1, 0, 0, 1, 0, 1, 1 };
    test::eq(img.width, 9);
    test::eq(img.height, 1);
    for (int i = 0; i < 9; i++)
    {
        char exp_r = bits[i] ? 255 : 0;
        test::eq(img.data[i * 3 + 0], exp_r);
        test::eq(img.data[i * 3 + 1], (char) 0);
        test::eq(img.data[i * 3 + 2], (char) 0);
    }
}

fn void pad_1bpp_width32_dword_boundary_pad0() @test
{
    char[] data = $embed("data/pad_1bpp_w32_pad0.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 32);
    test::eq(img.height, 1);
    for (int i = 0; i < 32; i++)
    {
        char exp_r = (i == 0 || i == 31) ? 255 : 0;
        test::eq(img.data[i * 3 + 0], exp_r);
        test::eq(img.data[i * 3 + 1], (char) 0);
        test::eq(img.data[i * 3 + 2], (char) 0);
    }
}

fn void pad_1bpp_width33_crosses_dword_boundary() @test
{
    char[] data = $embed("data/pad_1bpp_w33_pad3.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 33);
    test::eq(img.height, 1);
    for (int i = 0; i < 33; i++)
    {
        char exp_r = (i == 0 || i == 32) ? 255 : 0;
        test::eq(img.data[i * 3 + 0], exp_r);
        test::eq(img.data[i * 3 + 1], (char) 0);
        test::eq(img.data[i * 3 + 2], (char) 0);
    }
}

fn void vertical_flip_wide_row_exceeding_2048_temp_buffer() @test
{
    char[] data = $embed("data/vflip_wide_row_700x2_24bpp.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 700);
    test::eq(img.height, 2);
    test::eq(img.data.len, (sz) 700 * 2 * 3);

    // Row 0 (flipped from file row 1): cols 0..698 = (0x10, 0x20, 0x30), col 699 = (0xFD, 0xFE, 0xFF)
    for (sz x = 0; x < 699; x++)
    {
        test::eq(img.data[x * 3 + 0], (char) 0x10);
        test::eq(img.data[x * 3 + 1], (char) 0x20);
        test::eq(img.data[x * 3 + 2], (char) 0x30);
    }
    test::eq(img.data[699 * 3 + 0], (char) 0xFD);
    test::eq(img.data[699 * 3 + 1], (char) 0xFE);
    test::eq(img.data[699 * 3 + 2], (char) 0xFF);

    // Row 1 (flipped from file row 0): cols 0..698 = (0xAA, 0xBB, 0xCC), col 699 = (0x01, 0x02, 0x03)
    sz row1 = 700 * 3;
    for (sz x = 0; x < 699; x++)
    {
        test::eq(img.data[row1 + x * 3 + 0], (char) 0xAA);
        test::eq(img.data[row1 + x * 3 + 1], (char) 0xBB);
        test::eq(img.data[row1 + x * 3 + 2], (char) 0xCC);
    }
    test::eq(img.data[row1 + 699 * 3 + 0], (char) 0x01);
    test::eq(img.data[row1 + 699 * 3 + 1], (char) 0x02);
    test::eq(img.data[row1 + 699 * 3 + 2], (char) 0x03);
}

fn void assert_pal16_pattern(char[] data, int w, int h) @local
{
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, w);
    test::eq(img.height, h);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, (sz) w * h * 3);

    for (int y = 0; y < h; y++)
    {
        for (int x = 0; x < w; x++)
        {
            int ci = (x + y * 5) & 0xF;
            sz idx = ((sz) y * w + x) * 3;
            test::eq(img.data[idx + 0], (char) ((ci * 17) & 0xFF));
            test::eq(img.data[idx + 1], (char) ((ci * 31) & 0xFF));
            test::eq(img.data[idx + 2], (char) (255 - ci * 17));
        }
    }
}

fn void pad_4bpp_width1_odd_pad3() @test
{
    char[] data = $embed("data/pad_4bpp_w1_h2_pad3.bmp");
    assert_pal16_pattern(data, 1, 2);
}

fn void pad_4bpp_width3_odd_pad2() @test
{
    char[] data = $embed("data/pad_4bpp_w3_h2_pad2.bmp");
    assert_pal16_pattern(data, 3, 2);
}

fn void pad_4bpp_width7_odd_pad0() @test
{
    char[] data = $embed("data/pad_4bpp_w7_h2_pad0.bmp");
    assert_pal16_pattern(data, 7, 2);
}

fn void pad_4bpp_width8_even_pad0() @test
{
    char[] data = $embed("data/pad_4bpp_w8_h2_pad0.bmp");
    assert_pal16_pattern(data, 8, 2);
}

fn void pad_4bpp_width9_odd_crosses_dword_pad3() @test
{
    char[] data = $embed("data/pad_4bpp_w9_h2_pad3.bmp");
    assert_pal16_pattern(data, 9, 2);
}

fn void pad_4bpp_truncated_padding_returns_invalid_position() @test
{
    char[] data = $embed("data/pad_4bpp_w2_trunc_pad.bmp");
    test::@error(bmp::decode(mem, data), io::INVALID_POSITION);
}

fn void pad_8bpp_width1_odd_pad3() @test
{
    char[] data = $embed("data/pad_8bpp_w1_h2_pad3.bmp");
    assert_pal16_pattern(data, 1, 2);
}

fn void pad_8bpp_width3_odd_pad1() @test
{
    char[] data = $embed("data/pad_8bpp_w3_h2_pad1.bmp");
    assert_pal16_pattern(data, 3, 2);
}

fn void pad_8bpp_width5_odd_crosses_dword_pad3() @test
{
    char[] data = $embed("data/pad_8bpp_w5_h2_pad3.bmp");
    assert_pal16_pattern(data, 5, 2);
}

fn void pad_8bpp_truncated_second_pixel_returns_eof() @test
{
    char[] data = $embed("data/pad_8bpp_w2_trunc_second_pixel.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void vertical_flip_odd_height_3_preserves_middle_row() @test
{
    char[] data = $embed("data/dim_bottom_up_1x3_odd_height.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 3);
    // Row 0 = Blue, Row 1 = Green, Row 2 = Red
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0xFF);

    test::eq(img.data[3], (char) 0x00);
    test::eq(img.data[4], (char) 0xFF);
    test::eq(img.data[5], (char) 0x00);

    test::eq(img.data[6], (char) 0xFF);
    test::eq(img.data[7], (char) 0x00);
    test::eq(img.data[8], (char) 0x00);
}
