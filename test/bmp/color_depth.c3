module test::bmp::color_depth;

import std::io;
import std::gfx::image;
import std::gfx::image::bmp;

// --- Palette boundaries ---

fn void pal_8bpp_1x1_psize1_valid() @test
{
    char[] data = $embed("data/pal_8bpp_1x1_psize1.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x12);
    test::eq(img.data[1], (char) 0x34);
    test::eq(img.data[2], (char) 0x56);
}

fn void pal_8bpp_1x1_psize256_max_valid() @test
{
    char[] data = $embed("data/pal_8bpp_1x1_psize256.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0xFE);
    test::eq(img.data[1], (char) 0xDC);
    test::eq(img.data[2], (char) 0xBA);
}

fn void pal_8bpp_psize0_rejected() @test
{
    char[] data = $embed("data/pal_8bpp_1x1_psize0.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_PALETTE);
}

fn void pal_8bpp_psize257_rejected() @test
{
    char[] data = $embed("data/pal_8bpp_1x1_psize257.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_PALETTE);
}

fn void pal_8bpp_remainder_gap_skipped() @test
{
    char[] data = $embed("data/pal_8bpp_1x1_remainder_skip.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0x12);
    test::eq(img.data[1], (char) 0x34);
    test::eq(img.data[2], (char) 0x56);
}

fn void pal_os2_1bpp_rgb_triples_and_remainder_skip() @test
{
    char[] data = $embed("data/pal_os2_1bpp_1x1.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void pal_8bpp_truncated_palette_returns_eof() @test
{
    char[] data = $embed("data/pal_8bpp_trunc_palette.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

// --- Invalid & boundary bpp values ---

fn void bpp_0_rejected() @test
{
    char[] data = $embed("data/bpp_0.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void bpp_2_rejected() @test
{
    char[] data = $embed("data/bpp_2.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void bpp_15_rejected() @test
{
    char[] data = $embed("data/bpp_15.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void bpp_negative_one_rejected() @test
{
    char[] data = $embed("data/bpp_neg1.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void bpp_48_uncompressed_rejected() @test
{
    char[] data = $embed("data/bpp_48.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void os2_bpp_16_rejected() @test
{
    char[] data = $embed("data/bpp_os2_16.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

// --- Compression codes ---

fn void compress_rle8_rejected() @test
{
    char[] data = $embed("data/compress_rle8.bmp");
    test::@error(bmp::decode(mem, data), bmp::UNSUPPORTED_RLE);
}

fn void compress_rle4_rejected() @test
{
    char[] data = $embed("data/compress_rle4.bmp");
    test::@error(bmp::decode(mem, data), bmp::UNSUPPORTED_RLE);
}

fn void compress_bitfields_with_24bpp_rejected() @test
{
    char[] data = $embed("data/compress_bitfields_24bpp.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_COMPRESSION);
}

fn void compress_4_jpeg_rejected() @test
{
    char[] data = $embed("data/compress_4_jpeg.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_COMPRESSION);
}

// --- Bitfield & mask boundaries (16-bpp & 32-bpp) ---

fn void bitfields_16bpp_rgb555_default() @test
{
    char[] data = $embed("data/bf_16bpp_rgb555_default.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 132);
    test::eq(img.data[2], (char) 0);
}

fn void bitfields_16bpp_rgb565() @test
{
    char[] data = $embed("data/bf_16bpp_rgb565.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 132);
    test::eq(img.data[1], (char) 130);
    test::eq(img.data[2], (char) 255);
}

fn void bitfields_16bpp_v3_rgba4444() @test
{
    char[] data = $embed("data/bf_16bpp_rgba4444_v3.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data[0], (char) 0xFF);
    test::eq(img.data[1], (char) 0x88);
    test::eq(img.data[2], (char) 0x44);
    test::eq(img.data[3], (char) 0xAA);
}

fn void bitfields_16bpp_v3_rgba5551() @test
{
    char[] data = $embed("data/bf_16bpp_rgba5551_v3.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.width, 2);
    test::eq(img.height, 1);

    // Pixel 0: opaque magenta
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 255);
    test::eq(img.data[3], (char) 255);

    // Pixel 1: transparent green
    test::eq(img.data[4], (char) 0);
    test::eq(img.data[5], (char) 255);
    test::eq(img.data[6], (char) 0);
    test::eq(img.data[7], (char) 0);
}

fn void bitfields_32bpp_v1_rgb_easy_path() @test
{
    char[] data = $embed("data/bf_32bpp_v1_rgb.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void bitfields_32bpp_v3_bgra_easy_path() @test
{
    char[] data = $embed("data/bf_32bpp_v3_bgra_easy.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    test::eq(img.data[3], (char) 0x80);
}

fn void bitfields_32bpp_v3_rgba_swapped_shiftsigned_path() @test
{
    char[] data = $embed("data/bf_32bpp_v3_rgba_swapped.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    test::eq(img.data[3], (char) 0x44);
}

fn void bitfields_32bpp_v1_equal_masks_rejected() @test
{
    char[] data = $embed("data/bf_32bpp_v1_equal_masks.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_MASK);
}

fn void bitfields_32bpp_v3_zero_red_mask_rejected() @test
{
    char[] data = $embed("data/bf_32bpp_v3_zero_mask.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_MASK);
}

fn void bitfields_32bpp_v3_9bit_red_mask_rejected() @test
{
    char[] data = $embed("data/bf_32bpp_v3_9bit_mask.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_MASK);
}

fn void bitfields_32bpp_v3_9bit_alpha_mask_rejected() @test
{
    char[] data = $embed("data/bf_32bpp_v3_9bit_alpha_mask.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_MASK);
}

fn void pal_4bpp_out_of_range_index_decodes_zero() @test
{
    char[] data = $embed("data/pal_4bpp_oob_index_zeros.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixel 0 = Red (index 0), Pixel 1 = Black (index 15 > psize 2)
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 0);
    test::eq(img.data[5], (char) 0);
}

fn void pal_8bpp_out_of_range_index_decodes_zero() @test
{
    char[] data = $embed("data/pal_8bpp_oob_index_zeros.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Pixel 0 = Green (index 1), Pixel 1 = Black (index 200 > psize 2)
    test::eq(img.data[0], (char) 0);
    test::eq(img.data[1], (char) 255);
    test::eq(img.data[2], (char) 0);
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 0);
    test::eq(img.data[5], (char) 0);
}

fn void pal_os2_4bpp_3x2_rgb_triples() @test
{
    char[] data = $embed("data/pal_os2_4bpp_3x2.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    // Decoded row 0 (flipped from file row 1): White(3), Blue(2), Green(1)
    test::eq(img.data[0], (char) 255); test::eq(img.data[1], (char) 255); test::eq(img.data[2], (char) 255);
    test::eq(img.data[3], (char) 0);   test::eq(img.data[4], (char) 0);   test::eq(img.data[5], (char) 255);
    test::eq(img.data[6], (char) 0);   test::eq(img.data[7], (char) 255); test::eq(img.data[8], (char) 0);
    // Decoded row 1 (flipped from file row 0): Red(0), Green(1), Blue(2)
    test::eq(img.data[9],  (char) 255); test::eq(img.data[10], (char) 0);   test::eq(img.data[11], (char) 0);
    test::eq(img.data[12], (char) 0);   test::eq(img.data[13], (char) 255); test::eq(img.data[14], (char) 0);
    test::eq(img.data[15], (char) 0);   test::eq(img.data[16], (char) 0);   test::eq(img.data[17], (char) 255);
}

fn void pal_os2_8bpp_3x2_rgb_triples() @test
{
    char[] data = $embed("data/pal_os2_8bpp_3x2.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.data[0], (char) 255); test::eq(img.data[1], (char) 255); test::eq(img.data[2], (char) 255);
    test::eq(img.data[3], (char) 0);   test::eq(img.data[4], (char) 0);   test::eq(img.data[5], (char) 255);
    test::eq(img.data[6], (char) 0);   test::eq(img.data[7], (char) 255); test::eq(img.data[8], (char) 0);
    test::eq(img.data[9],  (char) 255); test::eq(img.data[10], (char) 0);   test::eq(img.data[11], (char) 0);
    test::eq(img.data[12], (char) 0);   test::eq(img.data[13], (char) 255); test::eq(img.data[14], (char) 0);
    test::eq(img.data[15], (char) 0);   test::eq(img.data[16], (char) 0);   test::eq(img.data[17], (char) 255);
}

fn void pal_8bpp_partial_3b_entry_rejected() @test
{
    char[] data = $embed("data/pal_8bpp_partial_entry_3b.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_PALETTE);
}

fn void bitfields_32bpp_v1_compress3_easy_path() @test
{
    char[] data = $embed("data/bf_32bpp_v1_bitfields_easy.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void bitfields_32bpp_v3_zero_alpha_mask_decodes_rgb() @test
{
    char[] data = $embed("data/bf_32bpp_v3_bitfields_no_alpha.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void bitfields_32bpp_v3_all_zero_alpha_preserved() @test
{
    char[] data = $embed("data/bf_32bpp_v3_all_zero_alpha_preserved.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data[0], (char) 0x11); test::eq(img.data[1], (char) 0x22); test::eq(img.data[2], (char) 0x33); test::eq(img.data[3], (char) 0x00);
    test::eq(img.data[4], (char) 0x44); test::eq(img.data[5], (char) 0x55); test::eq(img.data[6], (char) 0x66); test::eq(img.data[7], (char) 0x00);
}

fn void bitfields_32bpp_v3_1_2_3_7_bit_channels() @test
{
    char[] data = $embed("data/bf_32bpp_v3_channel_bitwidths.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 170);
    test::eq(img.data[2], (char) 182);
    test::eq(img.data[3], (char) 129);
}

fn void v3_24bpp_compress0_ignores_header_masks() @test
{
    char[] data = $embed("data/bf_v3_24bpp_compress0_ignores_header_masks.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void v3_8bpp_bitfields_rejected() @test
{
    char[] data = $embed("data/bf_v3_8bpp_compress3_rejected.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_COMPRESSION);
}

fn void os2_bpp_32_rejected() @test
{
    char[] data = $embed("data/bpp_os2_32.bmp");
    test::@error(bmp::decode(mem, data), image::UNSUPPORTED_DEPTH);
}
