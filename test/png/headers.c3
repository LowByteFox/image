module test::png::headers;

import std::io;
import std::gfx::image;
import std::gfx::image::png;

fn void empty_input_returns_not_png() @test
{
    char[] data = $embed("data/hdr_empty.png");
    test::@error(png::decode(mem, data), png::NOT_PNG);
}

fn void truncated_1b_magic_returns_not_png() @test
{
    char[] data = $embed("data/hdr_trunc_1b.png");
    test::@error(png::decode(mem, data), png::NOT_PNG);
}

fn void truncated_7b_magic_returns_not_png() @test
{
    char[] data = $embed("data/hdr_trunc_7b.png");
    test::@error(png::decode(mem, data), png::NOT_PNG);
}

fn void bad_magic_byte6_0x19_returns_not_png() @test
{
    char[] data = $embed("data/hdr_bad_magic_byte6_0x19.png");
    test::@error(png::decode(mem, data), png::NOT_PNG);
}

fn void bad_magic_ascii_returns_not_png() @test
{
    char[] data = $embed("data/hdr_bad_magic_ascii.png");
    test::@error(png::decode(mem, data), png::NOT_PNG);
}

fn void truncated_chunk_header_returns_eof() @test
{
    char[] data = $embed("data/hdr_trunc_chunk_hdr.png");
    test::@error(png::decode(mem, data), io::EOF);
}

fn void truncated_ihdr_body_returns_eof() @test
{
    char[] data = $embed("data/hdr_trunc_ihdr_body.png");
    test::@error(png::decode(mem, data), io::EOF);
}

fn void missing_ihdr_returns_corrupt_png() @test
{
    char[] data = $embed("data/hdr_missing_ihdr.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void ihdr_len_12_returns_bad_ihdr_len() @test
{
    char[] data = $embed("data/hdr_ihdr_len_12.png");
    test::@error(png::decode(mem, data), png::BAD_IHDR_LEN);
}

fn void ihdr_len_14_returns_bad_ihdr_len() @test
{
    char[] data = $embed("data/hdr_ihdr_len_14.png");
    test::@error(png::decode(mem, data), png::BAD_IHDR_LEN);
}

fn void multiple_ihdr_returns_multiple_ihdr() @test
{
    char[] data = $embed("data/hdr_multiple_ihdr.png");
    test::@error(png::decode(mem, data), png::MULTIPLE_IHDR);
}

fn void bad_compression_method_returns_unsupported_compression() @test
{
    char[] data = $embed("data/hdr_bad_comp_1.png");
    test::@error(png::decode(mem, data), image::UNSUPPORTED_COMPRESSION);
}

fn void bad_filter_method_returns_unsupported_filter() @test
{
    char[] data = $embed("data/hdr_bad_filter_1.png");
    test::@error(png::decode(mem, data), png::UNSUPPORTED_FILTER);
}

fn void bad_interlace_method_returns_bad_interlace_method() @test
{
    char[] data = $embed("data/hdr_bad_interlace_2.png");
    test::@error(png::decode(mem, data), png::BAD_INTERLACE_METHOD);
}

fn void missing_idat_returns_corrupt_png() @test
{
    char[] data = $embed("data/hdr_missing_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void test_png_probe_and_cursor_preservation() @test
{
    char[] valid = $embed("data/hdr_valid_1x1_rgb.png");
    char[] empty = $embed("data/hdr_empty.png");
    char[] trunc7 = $embed("data/hdr_trunc_7b.png");
    char[] bad19 = $embed("data/hdr_bad_magic_byte6_0x19.png");
    char[] bad_ascii = $embed("data/hdr_bad_magic_ascii.png");

    ByteReader r;
    r.init(valid);
    test::eq(png::test_png(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    // Non-zero starting cursor preserved after probe
    char[128] prefixed;
    prefixed[4 : valid.len] = valid[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(png::test_png(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);

    r.init(empty);
    test::eq(png::test_png(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(trunc7);
    test::eq(png::test_png(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad19);
    test::eq(png::test_png(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad_ascii);
    test::eq(png::test_png(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);
}

fn void read_valid_file_from_disk() @test
{
    Image img = png::read(mem, "test/png/data/hdr_valid_1x1_rgb.png")!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.PNG);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void read_missing_file_returns_not_found() @test
{
    test::@error(png::read(mem, "test/png/data/does_not_exist.png"), io::FILE_NOT_FOUND);
}
