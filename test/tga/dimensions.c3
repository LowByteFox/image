module test::tga::dimensions;

import std::gfx::image;
import std::gfx::image::tga;

fn void zero_width_rejected() @test
{
    char[] data = $embed("data/dim_w0_h1.tga");
    test::@error(tga::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_height_rejected() @test
{
    char[] data = $embed("data/dim_w1_h0.tga");
    test::@error(tga::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void zero_width_and_height_rejected() @test
{
    char[] data = $embed("data/dim_w0_h0.tga");
    test::@error(tga::decode(mem, data), image::INVALID_DIMENSIONS);
}

fn void horizontal_flip_1x1_preserves_pixel() @test
{
    char[] data = $embed("data/hflip_1x1_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void horizontal_flip_2x1_even_width() @test
{
    char[] data = $embed("data/hflip_2x1_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    // File: Red, Green -> Flipped: Green, Red
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0xFF);
    test::eq(img.data[2], (char) 0x00);

    test::eq(img.data[3], (char) 0xFF);
    test::eq(img.data[4], (char) 0x00);
    test::eq(img.data[5], (char) 0x00);
}

fn void horizontal_flip_3x1_odd_width_preserves_middle() @test
{
    char[] data = $embed("data/hflip_3x1_24bpp.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 3);
    test::eq(img.height, 1);
    // File: Red, Green, Blue -> Flipped: Blue, Green, Red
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

fn void write_tga_header(char[] buf, char cmap_type, char img_type, ushort pal_len, char pal_bits,
    ushort w, ushort h, char bpp, char desc) @local
{
    buf[0] = 0;
    buf[1] = cmap_type;
    buf[2] = img_type;
    buf[3] = 0; buf[4] = 0;
    buf[5] = (char) (pal_len & 0xFF);
    buf[6] = (char) (pal_len >> 8);
    buf[7] = pal_bits;
    buf[8] = 0; buf[9] = 0;
    buf[10] = 0; buf[11] = 0;
    buf[12] = (char) (w & 0xFF);
    buf[13] = (char) (w >> 8);
    buf[14] = (char) (h & 0xFF);
    buf[15] = (char) (h >> 8);
    buf[16] = bpp;
    buf[17] = desc;
}

fn void dim_256x256_uncomp_rgb24_bgr_swap_above_64k_pixels() @test
{
    sz pixels = 256 * 256;
    char[] buf = alloc::new_array(mem, char, 18 + pixels * 3);
    defer alloc::free(mem, buf);

    write_tga_header(buf, 0, 2, 0, 0, 256, 256, 24, 0x20);
    for (sz i = 0; i < pixels; i++)
    {
        buf[18 + i * 3 + 0] = 0x33; // B
        buf[18 + i * 3 + 1] = 0x22; // G
        buf[18 + i * 3 + 2] = 0x11; // R
    }

    Image img = tga::decode(mem, buf)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    sz last = (pixels - 1) * 3;
    test::eq(img.data[last + 0], (char) 0x11);
    test::eq(img.data[last + 1], (char) 0x22);
    test::eq(img.data[last + 2], (char) 0x33);
}

fn void dim_256x257_uncomp_gray8_above_64k_pixels() @test
{
    sz pixels = 256 * 257;
    char[] buf = alloc::new_array(mem, char, 18 + pixels);
    defer alloc::free(mem, buf);

    write_tga_header(buf, 0, 3, 0, 0, 256, 257, 8, 0x20);
    for (sz i = 0; i < pixels; i++) buf[18 + i] = 0x55;

    Image img = tga::decode(mem, buf)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0x55);
    test::eq(img.data[256 * 256], (char) 0x55);
    test::eq(img.data[pixels - 1], (char) 0x55);
}

fn void dim_256x256_uncomp_indexed8_above_64k_pixels() @test
{
    sz pixels = 256 * 256;
    char[] buf = alloc::new_array(mem, char, 18 + 1 + pixels);
    defer alloc::free(mem, buf);

    write_tga_header(buf, 1, 1, 1, 8, 256, 256, 8, 0x20);
    buf[18] = 0x77;
    for (sz i = 0; i < pixels; i++) buf[19 + i] = 0;

    Image img = tga::decode(mem, buf)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0x77);
    test::eq(img.data[pixels - 1], (char) 0x77);
}

fn void dim_256x256_rle_gray8_above_64k_pixels() @test
{
    char[] data = $embed("data/bug4_256x256_rle_gray8.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data.len, (sz) 256 * 256);
    test::eq(img.data[0], (char) 0xAB);
    test::eq(img.data[65535], (char) 0xAB);
}
