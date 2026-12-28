module test::bmp::bugs;

import std::io;
import std::gfx::image;
import std::gfx::image::bmp;

fn void assert_decode_rejected(char[] data, String label) @local
{
    Image? res = bmp::decode(mem, data);
    if (try img = res)
    {
        alloc::free(mem, img.data);
        test::@check(false, "expected decode error for %s, but succeeded (%dx%d, channel=%s)",
            label, img.width, img.height, img.channel);
    }
}

fn char poison_stack() @noinline @local
{
    char[4096] buf;
    for (sz i = 0; i < buf.len; i++)
    {
        buf[i] = 0xFF;
    }
    return buf[0] & buf[4095];
}

// BUG-1: src/decoders/bmp.c3:136 uses `i++` instead of `i += 2` while emitting 2 pixels/iteration.
// Valid 4-bpp BMP with width >= 2 panics with out-of-bounds write on `out[z++]`.
fn void bug1_4bpp_width2_decodes_without_oob() @test
{
    char[] data = $embed("data/bug_4bpp_2x1_oob.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    // Pixel 0: Red, Pixel 1: Green
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[5], (char) 0);
}

// BUG-1: Valid 8-bpp BMP with width == 2 panics with out-of-bounds write on `out[z++]`.
fn void bug1_8bpp_width2_decodes_without_oob() @test
{
    char[] data = $embed("data/bug_8bpp_2x1_oob.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 0);
    test::eq(img.data[2], (char) 0);
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[5], (char) 0);
}

// BUG-1: Valid 8-bpp BMP with width == 4 (pad == 0) hits premature io::EOF.
fn void bug1_8bpp_width4_no_premature_eof() @test
{
    char[] data = $embed("data/bug_8bpp_4x1_premature_eof.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 4);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[3], (char) 0);
    test::eq(img.data[4], (char) 255);
    test::eq(img.data[6], (char) 255);
    test::eq(img.data[10], (char) 255);
}

// BUG-2: src/decoders/bmp.c3:320-329 does not reject negative `compress`,
// letting V3/V4/V5 with compress=-1 and bpp=48 succeed as a 32-bpp decode.
fn void bug2_v3_negative_compression_48bpp_rejected() @test
{
    char[] data = $embed("data/bug_v3_neg_compress_48bpp.bmp");
    assert_decode_rejected(data, "v3 compress=-1 bpp=48");
}

// BUG-2: V3 with compress=-1, bpp=24, and ma=0xff succeeds as an RGBA image.
fn void bug2_v3_negative_compression_24bpp_rgba_rejected() @test
{
    char[] data = $embed("data/bug_v3_neg_compress_24bpp_rgba.bmp");
    assert_decode_rejected(data, "v3 compress=-1 bpp=24 ma=0xff");
}

// BUG-4: src/decoders/bmp.c3:331-335 discards trailing V1 header reads with (void),
// so a 34-byte truncated header passes parse_header and attempts a 768 TiB allocation (OUT_OF_MEMORY)
// instead of failing with io::EOF during header parsing.
fn void bug4_v1_truncated_34b_header_fails_with_eof_not_oom() @test
{
    char[] data = $embed("data/bug_v1_trunc_34b_huge_dims.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

// BUG-4: src/decoders/bmp.c3:375-390 discards trailing V4/V5 header reads with (void),
// so a 70-byte truncated V4 header passes parse_header and hits OUT_OF_MEMORY instead of io::EOF.
fn void bug4_v4_truncated_70b_header_fails_with_eof_not_oom() @test
{
    char[] data = $embed("data/bug_v4_trunc_70b_huge_dims.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

// BUG-6: src/decoders/bmp.c3:28 declares `Image image @noinit;` and never initializes
// `depth`, `is_hdr`, or `is_iphone_png`, returning stack garbage.
fn void bug6_info_bitstruct_flags_zero_initialized() @test
{
    char[] data = $embed("data/valid_os2_24bpp_1x1.bmp");
    test::eq(poison_stack(), (char) 0xFF);

    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.depth, image::Depth.U8);
    test::eq(img.is_hdr, false);
    test::eq(img.is_iphone_png, false);
    test::@check(img.anim == null);
}
