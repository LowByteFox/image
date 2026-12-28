module test::png::chunks;

import std::gfx::image;
import std::gfx::image::png;

fn void ancillary_chunks_skipped_cleanly() @test
{
    char[] data = $embed("data/chk_ancillary_skipped.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void zero_byte_idat_before_valid_idat_accepted() @test
{
    char[] data = $embed("data/chk_zero_idat_then_valid.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void only_zero_byte_idat_rejected() @test
{
    char[] data = $embed("data/chk_only_zero_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void multi_idat_1byte_each_reassembled() @test
{
    char[] data = $embed("data/chk_multi_idat_1byte_each.png");
    Image img = png::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void idat_length_over_1gib_returns_idat_too_large() @test
{
    char[] data = $embed("data/chk_idat_too_large.png");
    test::@error(png::decode(mem, data), png::IDAT_TOO_LARGE);
}

fn void zlib_truncated_5bytes_returns_truncated_zlib_stream() @test
{
    char[] data = $embed("data/zlib_trunc_5b.png");
    test::@error(png::decode(mem, data), png::TRUNCATED_ZLIB_STREAM);
}

fn void zlib_bad_fcheck_returns_invalid_zlib_header() @test
{
    char[] data = $embed("data/zlib_bad_fcheck.png");
    test::@error(png::decode(mem, data), png::INVALID_ZLIB_HEADER);
}

fn void zlib_bad_cm_returns_invalid_zlib_header() @test
{
    char[] data = $embed("data/zlib_bad_cm.png");
    test::@error(png::decode(mem, data), png::INVALID_ZLIB_HEADER);
}

fn void zlib_bad_cinfo_returns_invalid_zlib_header() @test
{
    char[] data = $embed("data/zlib_bad_cinfo.png");
    test::@error(png::decode(mem, data), png::INVALID_ZLIB_HEADER);
}

fn void zlib_fdict_returns_unsupported_zlib_dict() @test
{
    char[] data = $embed("data/zlib_fdict.png");
    test::@error(png::decode(mem, data), png::UNSUPPORTED_ZLIB_DICT);
}
