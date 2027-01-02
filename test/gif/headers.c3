module test::gif::headers;

import std::io;
import std::gfx::image;
import std::gfx::image::gif @public;

fn void empty_input_returns_eof() @test
{
    char[] data = $embed("data/empty.gif");
    test::@error(gif::decode(mem, data), io::EOF);
}

fn void truncated_3b_magic_returns_eof() @test
{
    char[] data = $embed("data/trunc_3b_magic.gif");
    test::@error(gif::decode(mem, data), io::EOF);
}

fn void truncated_5b_magic_returns_eof() @test
{
    char[] data = $embed("data/trunc_5b_magic.gif");
    test::@error(gif::decode(mem, data), io::EOF);
}

fn void bad_magic_88a_returns_corrupt_gif() @test
{
    char[] data = $embed("data/bad_magic_88a.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void bad_magic_89b_returns_corrupt_gif() @test
{
    char[] data = $embed("data/bad_magic_89b.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void bad_magic_png_returns_corrupt_gif() @test
{
    char[] data = $embed("data/bad_magic_png.gif");
    test::@error(gif::decode(mem, data), gif::CORRUPT_GIF);
}

fn void truncated_lsd_returns_eof() @test
{
    char[] data = $embed("data/trunc_lsd_10b.gif");
    test::@error(gif::decode(mem, data), io::EOF);
}

fn void truncated_gct_returns_eof() @test
{
    char[] data = $embed("data/trunc_gct.gif");
    test::@error(gif::decode(mem, data), io::EOF);
}

fn void valid_gif87a_1x1() @test
{
    char[] data = $embed("data/valid_gif87a_1x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.GIF);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.is_hdr, false);
    test::eq(img.is_iphone_png, false);
    test::@check(img.anim == null);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0xFF);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF);
}

fn void valid_gif89a_1x1() @test
{
    char[] data = $embed("data/valid_gif89a_1x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.GIF);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 4);
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0xFF);
    test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF);
}

fn void test_probe_and_cursor_preservation() @test
{
    char[] valid87 = $embed("data/valid_gif87a_1x1.gif");
    char[] valid89 = $embed("data/valid_gif89a_1x1.gif");
    char[] bad88 = $embed("data/bad_magic_88a.gif");
    char[] bad89b = $embed("data/bad_magic_89b.gif");
    char[] trunc3 = $embed("data/trunc_3b_magic.gif");
    char[] empty = $embed("data/empty.gif");

    ByteReader r;
    r.init(valid87);
    test::eq(gif::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    r.init(valid89);
    test::eq(gif::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    // Non-zero starting cursor preserved after probe
    char[128] prefixed;
    prefixed[4 : valid89.len] = valid89[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(gif::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);

    r.init(bad88);
    test::eq(gif::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad89b);
    test::eq(gif::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(trunc3);
    test::eq(gif::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(empty);
    test::eq(gif::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);
}

fn void read_valid_file_from_disk() @test
{
    GfxImage img = gif::read(mem, "test/gif/data/valid_gif89a_1x1.gif")!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.GIF);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 0x00);
    test::eq(img.data[1], (char) 0xFF);
    test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF);
}

fn void read_missing_file_returns_not_found() @test
{
    test::@error(gif::read(mem, "test/gif/data/does_not_exist.gif"), io::FILE_NOT_FOUND);
}

fn void zero_frame_trailer_returns_no_more_frames() @test
{
    char[] data = $embed("data/zero_frames_trailer.gif");
    test::@error(gif::decode(mem, data), image::NO_MORE_FRAMES);
}

fn void extensions_before_first_frame_skipped() @test
{
    char[] data = $embed("data/extensions_before_frame.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.data.len, 8);
    // Pixel 0: Red, Pixel 1: Blue
    test::eq(img.data[0], (char) 0xFF);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF);
    test::eq(img.data[4], (char) 0x00);
    test::eq(img.data[5], (char) 0x00);
    test::eq(img.data[6], (char) 0xFF);
    test::eq(img.data[7], (char) 0xFF);
}

fn void two_frames_with_trailing_bytes_decodes_first_frame() @test
{
    char[] data = $embed("data/two_frames_with_trailing.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 1);
    test::eq(img.data.len, 8);
    // First frame pixels: Red, Green
    test::eq(img.data[0], (char) 0xFF);
    test::eq(img.data[1], (char) 0x00);
    test::eq(img.data[2], (char) 0x00);
    test::eq(img.data[3], (char) 0xFF);
    test::eq(img.data[4], (char) 0x00);
    test::eq(img.data[5], (char) 0xFF);
    test::eq(img.data[6], (char) 0x00);
    test::eq(img.data[7], (char) 0xFF);
}
