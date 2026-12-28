module test::bmp::headers;

import std::io;
import std::gfx::image;
import std::gfx::image::bmp;

fn void empty_input_returns_not_bmp() @test
{
    char[] data = $embed("data/empty.bmp");
    test::@error(bmp::decode(mem, data), bmp::NOT_BMP);
}

fn void truncated_1b_magic_returns_not_bmp() @test
{
    char[] data = $embed("data/trunc_1b_magic.bmp");
    test::@error(bmp::decode(mem, data), bmp::NOT_BMP);
}

fn void bad_magic_returns_not_bmp() @test
{
    char[] data = $embed("data/bad_magic.bmp");
    test::@error(bmp::decode(mem, data), bmp::NOT_BMP);
}

fn void truncated_13b_file_header_returns_eof() @test
{
    char[] data = $embed("data/trunc_13b_filehdr.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_17b_dib_size_returns_eof() @test
{
    char[] data = $embed("data/trunc_17b_dibsize.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_18b_after_dib_size_returns_eof() @test
{
    char[] data = $embed("data/trunc_18b_after_dibsize.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_26b_at_planes_returns_corrupt_data() @test
{
    char[] data = $embed("data/trunc_26b_planes.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void truncated_58b_v1_bitfields_returns_eof() @test
{
    char[] data = $embed("data/trunc_58b_v1_bitfields.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void unknown_dib_header_size_52_rejected() @test
{
    char[] data = $embed("data/unknown_hsz_52.bmp");
    test::@error(bmp::decode(mem, data), bmp::UNKNOWN_HEADER_VERSION);
}

fn void invalid_planes_zero_returns_corrupt_data() @test
{
    char[] data = $embed("data/bad_planes_0.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void invalid_planes_two_returns_corrupt_data() @test
{
    char[] data = $embed("data/bad_planes_2.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void negative_data_offset_returns_invalid_header() @test
{
    char[] data = $embed("data/offset_negative.bmp");
    test::@error(bmp::decode(mem, data), image::INVALID_HEADER);
}

fn void offset_less_than_v1_header_returns_corrupt_data() @test
{
    char[] data = $embed("data/offset_lt_header_v1.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void offset_less_than_v1_bitfields_header_returns_corrupt_data() @test
{
    char[] data = $embed("data/offset_lt_header_bitfields.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void offset_gap_1024_bytes_accepted() @test
{
    char[] data = $embed("data/offset_gap_1024_valid.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.BMP);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void offset_gap_1025_bytes_rejected() @test
{
    char[] data = $embed("data/offset_gap_1025_invalid.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void offset_gap_truncated_returns_invalid_position() @test
{
    char[] data = $embed("data/offset_gap_truncated.bmp");
    test::@error(bmp::decode(mem, data), io::INVALID_POSITION);
}

fn void valid_os2_hsz12_24bpp_1x1() @test
{
    char[] data = $embed("data/valid_os2_24bpp_1x1.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.BMP);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void valid_v3_hsz56_32bpp_1x1() @test
{
    char[] data = $embed("data/valid_v3_32bpp_1x1.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.BMP);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    test::eq(img.data[3], (char) 0x80);
}

fn void valid_v4_hsz108_32bpp_1x1() @test
{
    char[] data = $embed("data/valid_v4_32bpp_1x1.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.BMP);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    test::eq(img.data[3], (char) 0x80);
}

fn void valid_v5_hsz124_32bpp_1x1() @test
{
    char[] data = $embed("data/valid_v5_32bpp_1x1.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.BMP);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
    test::eq(img.data[3], (char) 0x80);
}

fn void test_bmp_probe_and_cursor_preservation() @test
{
    char[] valid_os2 = $embed("data/valid_os2_24bpp_1x1.bmp");
    char[] valid_v5 = $embed("data/valid_v5_32bpp_1x1.bmp");
    char[] trunc_17 = $embed("data/trunc_17b_dibsize.bmp");
    char[] unknown_52 = $embed("data/unknown_hsz_52.bmp");
    char[] bad_magic = $embed("data/bad_magic.bmp");

    ByteReader r;
    r.init(valid_os2);
    test::eq(bmp::test_bmp(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    // Non-zero starting cursor preserved after probe
    char[64] prefixed;
    prefixed[4 : valid_os2.len] = valid_os2[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(bmp::test_bmp(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);

    r.init(valid_v5);
    test::eq(bmp::test_bmp(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    r.init(trunc_17);
    test::eq(bmp::test_bmp(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(unknown_52);
    test::eq(bmp::test_bmp(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad_magic);
    test::eq(bmp::test_bmp(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);
}

fn void truncated_25b_os2_bpp_returns_eof() @test
{
    char[] data = $embed("data/trunc_25b_os2_bpp.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_53b_v1_tail_returns_eof() @test
{
    char[] data = $embed("data/trunc_53b_v1_tail.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_69b_v3_tail_returns_eof() @test
{
    char[] data = $embed("data/trunc_69b_v3_tail.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_121b_v4_tail_returns_eof() @test
{
    char[] data = $embed("data/trunc_121b_v4_tail.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void truncated_137b_v5_tail_returns_eof() @test
{
    char[] data = $embed("data/trunc_137b_v5_tail.bmp");
    test::@error(bmp::decode(mem, data), io::EOF);
}

fn void os2_invalid_planes_zero_returns_corrupt_data() @test
{
    char[] data = $embed("data/os2_bad_planes_0.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void os2_offset_less_than_header_returns_corrupt_data() @test
{
    char[] data = $embed("data/os2_offset_lt_header.bmp");
    test::@error(bmp::decode(mem, data), image::CORRUPT_DATA);
}

fn void valid_v5_trailing_bytes_ignored() @test
{
    char[] data = $embed("data/valid_v5_with_trailing_bytes.bmp");
    Image img = bmp::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void read_valid_file_from_disk() @test
{
    Image img = bmp::read(mem, "test/bmp/data/valid_os2_24bpp_1x1.bmp")!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.BMP);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void read_missing_file_returns_not_found() @test
{
    test::@error(bmp::read(mem, "test/bmp/data/does_not_exist.bmp"), io::FILE_NOT_FOUND);
}
