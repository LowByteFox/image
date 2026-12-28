module test::tga::color_depth;

import std::io;
import std::gfx::image;
import std::gfx::image::tga;

// --- Uncompressed grayscale & true-color ---

fn void gray_8bpp_uncompressed() @test
{
    char[] data = $embed("data/gray8_3x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.width, 3);
    test::eq(img.height, 1);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0x7F);
    test::eq(img.data[2], (char) 0xFF);
}

fn void gray_alpha_16bpp_uncompressed() @test
{
    char[] data = $embed("data/gray_alpha16_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY_ALPHA);
    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x10);
    test::eq(img.data[1], (char) 0x80);
    test::eq(img.data[2], (char) 0xFE);
    test::eq(img.data[3], (char) 0x00);
}

fn void rgb_15bpp_uncompressed() @test
{
    char[] data = $embed("data/rgb15_3x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 3);
    test::eq(img.height, 1);
    test::eq(img.data.len, 9);

    // Pixel 0: (31, 0, 0) -> (255, 0, 0)
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);
    // Pixel 1: (0, 31, 0) -> (0, 255, 0)
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[5], (char) 0);
    // Pixel 2: MSB set (ignored), (16, 15, 31) -> (131, 123, 255)
    test::eq(img.data[6], (char) 131);
    test::eq(img.data[7], (char) 123);
    test::eq(img.data[8], (char) 255);
}

fn void rgb_16bpp_uncompressed() @test
{
    char[] data = $embed("data/rgb16_3x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[5], (char) 0);
    test::eq(img.data[6], (char) 131);
    test::eq(img.data[7], (char) 123);
    test::eq(img.data[8], (char) 255);
}

fn void rgb_24bpp_bgr_to_rgb_swap() @test
{
    char[] data = $embed("data/rgb24_3x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0x00); test::eq(img.data[4], (char) 0xFF); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0xFF);
}

fn void rgba_32bpp_bgra_to_rgba_preserves_zero_alpha() @test
{
    char[] data = $embed("data/rgba32_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 8);
    test::eq(img.data[0], (char) 0x11); test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33); test::eq(img.data[3], (char) 0x80);
    test::eq(img.data[4], (char) 0x44); test::eq(img.data[5], (char) 0x55);
    test::eq(img.data[6], (char) 0x66); test::eq(img.data[7], (char) 0x00);
}

// --- Paletted / color-mapped ---

fn void paletted_8bit_idx_8bit_gray_palette() @test
{
    char[] data = $embed("data/pal8_gray8_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY);
    test::eq(img.data[0], (char) 0xAB);
    test::eq(img.data[1], (char) 0x12);
}

fn void paletted_8bit_idx_15bit_rgb_palette() @test
{
    char[] data = $embed("data/pal8_rgb15_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    // idx 1 -> (131, 123, 255), idx 0 -> (255, 0, 0)
    test::eq(img.data[0], (char) 131); test::eq(img.data[1], (char) 123); test::eq(img.data[2], (char) 255);
    test::eq(img.data[3], (char) 255); test::eq(img.data[4], (char) 0);   test::eq(img.data[5], (char) 0);
}

fn void paletted_8bit_idx_16bit_rgb_palette() @test
{
    char[] data = $embed("data/pal8_rgb16_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    // idx 0 -> (0, 255, 0), idx 1 -> (131, 123, 255)
    test::eq(img.data[0], (char) 0);   test::eq(img.data[1], (char) 255); test::eq(img.data[2], (char) 0);
    test::eq(img.data[3], (char) 131); test::eq(img.data[4], (char) 123); test::eq(img.data[5], (char) 255);
}

fn void paletted_8bit_idx_24bit_rgb_palette() @test
{
    char[] data = $embed("data/pal8_rgb24_3x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    // indices [2, 0, 1] -> Blue, Red, Green
    test::eq(img.data[0], (char) 0x00); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0xFF);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0xFF); test::eq(img.data[8], (char) 0x00);
}

fn void paletted_8bit_idx_32bit_rgba_palette() @test
{
    char[] data = $embed("data/pal8_rgba32_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    // indices [1, 0]
    test::eq(img.data[0], (char) 0x44); test::eq(img.data[1], (char) 0x55);
    test::eq(img.data[2], (char) 0x66); test::eq(img.data[3], (char) 0xFF);
    test::eq(img.data[4], (char) 0x11); test::eq(img.data[5], (char) 0x22);
    test::eq(img.data[6], (char) 0x33); test::eq(img.data[7], (char) 0x80);
}

fn void paletted_16bit_idx_above_255() @test
{
    char[] data = $embed("data/pal16_rgb24_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    // indices [299, 0]
    test::eq(img.data[0], (char) 0x10); test::eq(img.data[1], (char) 0x20); test::eq(img.data[2], (char) 0x30);
    test::eq(img.data[3], (char) 0x03); test::eq(img.data[4], (char) 0x02); test::eq(img.data[5], (char) 0x01);
}

fn void paletted_oob_index_clamps_to_entry_zero() @test
{
    char[] data = $embed("data/pal8_oob_index_2x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixel 0 = idx 1 (Green), Pixel 1 = idx 200 -> clamped to idx 0 (Red)
    test::eq(img.data[0], (char) 0x00); test::eq(img.data[1], (char) 0xFF); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF); test::eq(img.data[4], (char) 0x00); test::eq(img.data[5], (char) 0x00);
}

fn void paletted_zero_length_returns_invalid_palette() @test
{
    char[] data = $embed("data/pal8_empty_palette.tga");
    test::@error(tga::decode(mem, data), image::INVALID_PALETTE);
}

// --- Unsupported depths ---

fn void unsupported_bpp_0_rejected() @test
{
    char[] data = $embed("data/unsupported_bpp_0.tga");
    test::@error(tga::decode(mem, data), tga::UNSUPPORTED_CHANNEL);
}

fn void unsupported_bpp_4_rejected() @test
{
    char[] data = $embed("data/unsupported_bpp_4.tga");
    test::@error(tga::decode(mem, data), tga::UNSUPPORTED_CHANNEL);
}

fn void unsupported_bpp_48_rejected() @test
{
    char[] data = $embed("data/unsupported_bpp_48.tga");
    test::@error(tga::decode(mem, data), tga::UNSUPPORTED_CHANNEL);
}

fn void unsupported_palette_bits_12_rejected() @test
{
    char[] data = $embed("data/unsupported_pal_bits_12.tga");
    test::@error(tga::decode(mem, data), tga::UNSUPPORTED_CHANNEL);
}

// --- Single-packet RLE ---

fn void rle_single_run_24bpp_4x1() @test
{
    char[] data = $embed("data/rle_single_run_24bpp_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 4);
    test::eq(img.height, 1);
    for (int i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 3 + 0], (char) 0x11);
        test::eq(img.data[i * 3 + 1], (char) 0x22);
        test::eq(img.data[i * 3 + 2], (char) 0x33);
    }
}

fn void rle_single_raw_24bpp_3x1() @test
{
    char[] data = $embed("data/rle_single_raw_24bpp_3x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0xFF); test::eq(img.data[1], (char) 0x00); test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0x00); test::eq(img.data[4], (char) 0xFF); test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0x00); test::eq(img.data[7], (char) 0x00); test::eq(img.data[8], (char) 0xFF);
}

fn void rle_single_run_gray8_4x1() @test
{
    char[] data = $embed("data/rle_single_run_gray8_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.GRAY);
    for (int i = 0; i < 4; i++) test::eq(img.data[i], (char) 0x5A);
}

fn void rle_single_run_pal8_4x1() @test
{
    char[] data = $embed("data/rle_single_run_pal8_4x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    for (int i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 3 + 0], (char) 0x11);
        test::eq(img.data[i * 3 + 1], (char) 0x22);
        test::eq(img.data[i * 3 + 2], (char) 0x33);
    }
}

// --- Truncated streams (read_byte / read_le_ushort paths) ---

fn void truncated_rgb16_pixel_returns_eof() @test
{
    char[] data = $embed("data/trunc_rgb16_pixel.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void truncated_rle_packet_header_returns_eof() @test
{
    char[] data = $embed("data/trunc_rle_packet_hdr.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void truncated_rle_pixel_body_returns_eof() @test
{
    char[] data = $embed("data/trunc_rle_pixel_body.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void truncated_rgb16_palette_returns_eof() @test
{
    char[] data = $embed("data/trunc_pal16_rgb16.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void truncated_indexed_pixel_returns_eof() @test
{
    char[] data = $embed("data/trunc_indexed_pixel.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}
