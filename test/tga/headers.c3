module test::tga::headers;

import std::io;
import std::gfx::image;
import std::gfx::image::tga;

fn char poison_stack() @noinline @local
{
    char[4096] buf;
    for (sz i = 0; i < buf.len; i++)
    {
        buf[i] = 0xFF;
    }
    return buf[0] & buf[4095];
}

fn void empty_input_returns_eof() @test
{
    char[] data = $embed("data/empty.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void truncated_1b_header_returns_eof() @test
{
    char[] data = $embed("data/trunc_1b.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void truncated_17b_header_returns_eof() @test
{
    char[] data = $embed("data/trunc_17b_header.tga");
    test::@error(tga::decode(mem, data), io::EOF);
}

fn void valid_24bpp_1x1_decodes() @test
{
    char[] data = $embed("data/valid_24bpp_1x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.TGA);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void image_id_offset_15_skipped() @test
{
    char[] data = $embed("data/valid_offset_15_1x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void image_id_offset_255_max_skipped() @test
{
    char[] data = $embed("data/valid_offset_255_1x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void truncated_image_id_returns_invalid_position() @test
{
    char[] data = $embed("data/trunc_offset_15.tga");
    test::@error(tga::decode(mem, data), io::INVALID_POSITION);
}

fn void trailing_tga2_footer_ignored() @test
{
    char[] data = $embed("data/valid_trailing_footer_1x1.tga");
    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.TGA);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void info_bitstruct_flags_zero_initialized() @test
{
    char[] data = $embed("data/valid_24bpp_1x1.tga");
    test::eq(poison_stack(), (char) 0xFF);

    Image img = tga::decode(mem, data)!!;
    defer alloc::free(mem, img.data);

    test::eq(img.depth, image::Depth.U8);
    test::eq(img.is_hdr, false);
    test::eq(img.is_iphone_png, false);
    test::@check(img.anim == null);
}

fn void test_tga_paletted_probe_and_cursor_preservation() @test
{
    char[] valid_pal = $embed("data/valid_pal8_24bpp_1x1.tga");
    char[] empty = $embed("data/empty.tga");
    char[] not_tga = $embed("data/not_tga_cmap2.tga");

    ByteReader r;
    r.init(valid_pal);
    test::eq(tga::test_tga(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    // Non-zero starting cursor preserved after probe
    char[64] prefixed;
    prefixed[4 : valid_pal.len] = valid_pal[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(tga::test_tga(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);

    r.init(empty);
    test::eq(tga::test_tga(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(not_tga);
    test::eq(tga::test_tga(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);
}

fn void read_valid_file_from_disk() @test
{
    Image img = tga::read(mem, "test/tga/data/valid_24bpp_1x1.tga")!!;
    defer alloc::free(mem, img.data);

    test::eq(img.type, image::Type.TGA);
    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x11);
    test::eq(img.data[1], (char) 0x22);
    test::eq(img.data[2], (char) 0x33);
}

fn void read_missing_file_returns_not_found() @test
{
    test::@error(tga::read(mem, "test/tga/data/does_not_exist.tga"), io::FILE_NOT_FOUND);
}
