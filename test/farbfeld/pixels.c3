module test::farbfeld::pixels;

import std::gfx::image;
import std::gfx::image::ff @public;

fn void big_endian_16bit_rgba_channel_order_and_host_endian_storage() @test
{
    char[] data = $embed("data/valid_1x1.ff");
    Image img = ff::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.depth, image::Depth.U16);
    test::eq(img.data.len, 8);

    // File bytes are BE: 01 02 | 03 04 | 05 06 | 07 08
    ushort *samples = (ushort*) img.data.ptr;
    test::eq(samples[0], (ushort) 0x0102);
    test::eq(samples[1], (ushort) 0x0304);
    test::eq(samples[2], (ushort) 0x0506);
    test::eq(samples[3], (ushort) 0x0708);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0x0102);
    test::eq(px[0][1], (ushort) 0x0304);
    test::eq(px[0][2], (ushort) 0x0506);
    test::eq(px[0][3], (ushort) 0x0708);
}

fn void u16_boundary_values_and_zero_alpha_preserved() @test
{
    char[] data = $embed("data/pixels_boundaries_4x1.ff");
    Image img = ff::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 4);
    test::eq(img.height, 1);
    test::eq(img.data.len, 32);

    Rgba16 *px = (Rgba16*) img.data.ptr;

    // Pixel 0: all zero
    test::eq(px[0][0], (ushort) 0x0000);
    test::eq(px[0][1], (ushort) 0x0000);
    test::eq(px[0][2], (ushort) 0x0000);
    test::eq(px[0][3], (ushort) 0x0000);

    // Pixel 1: all max (0xFFFF)
    test::eq(px[1][0], (ushort) 0xFFFF);
    test::eq(px[1][1], (ushort) 0xFFFF);
    test::eq(px[1][2], (ushort) 0xFFFF);
    test::eq(px[1][3], (ushort) 0xFFFF);

    // Pixel 2: MSB / half / high-low byte boundaries
    test::eq(px[2][0], (ushort) 0x8000);
    test::eq(px[2][1], (ushort) 0x7FFF);
    test::eq(px[2][2], (ushort) 0xFF00);
    test::eq(px[2][3], (ushort) 0x00FF);

    // Pixel 3: high-bit RGB with zero alpha preserved verbatim
    test::eq(px[3][0], (ushort) 0x8001);
    test::eq(px[3][1], (ushort) 0xFEFF);
    test::eq(px[3][2], (ushort) 0x0001);
    test::eq(px[3][3], (ushort) 0x0000);
}

fn void super_luminous_rgb_gt_alpha_preserved_verbatim() @test
{
    // Farbfeld uses premultiplied alpha by convention, but decoder must preserve raw 16-bit values untouched.
    char[] data = $embed("data/pixels_super_luminous_1x1.ff");
    Image img = ff::decode(mem, data)!!;
    defer img.destroy();

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0xFFFF);
    test::eq(px[0][1], (ushort) 0xABCD);
    test::eq(px[0][2], (ushort) 0x1234);
    test::eq(px[0][3], (ushort) 0x0001);
}

fn void frame_as_macro_computes_exact_lengths_for_all_types() @test
{
    char[] data = $embed("data/pixels_boundaries_4x1.ff");
    Image img = ff::decode(mem, data)!!;
    defer img.destroy();

    Frame frame = (Frame) img.data; // 32 bytes (4 Rgba16 pixels)
    test::eq(frame.len, 32);

    Rgba16[] rgba16 = frame.as(Rgba16);
    test::eq(rgba16.len, 4);
    test::eq(rgba16[1][0], (ushort) 0xFFFF);
    test::eq(rgba16[2][0], (ushort) 0x8000);
    test::eq(rgba16[2][1], (ushort) 0x7FFF);
    test::eq(rgba16[2][2], (ushort) 0xFF00);
    test::eq(rgba16[2][3], (ushort) 0x00FF);

    char[24] buf; // divisible by 1, 2, 3, 4, 8
    Frame f = (Frame) &buf;
    test::eq(f.as(Gray8).len, 24);
    test::eq(f.as(GrayAlpha8).len, 12);
    test::eq(f.as(Rgb8).len, 8);
    test::eq(f.as(Rgba8).len, 6);
    test::eq(f.as(Rgba16).len, 3);
}
