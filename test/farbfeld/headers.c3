module test::farbfeld::headers;

import std::io;
import std::gfx::image;
import std::gfx::image::ff @public;

fn char poison_stack() @noinline @local
{
    char[4096] buf;
    for (sz i = 0; i < buf.len; i++)
    {
        buf[i] = 0xFF;
    }
    return buf[0] & buf[4095];
}

fn void empty_input_returns_not_farbfeld() @test
{
    char[] data = $embed("data/empty.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void truncated_1b_magic_returns_not_farbfeld() @test
{
    char[] data = $embed("data/trunc_1b_magic.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void truncated_7b_magic_returns_not_farbfeld() @test
{
    char[] data = $embed("data/trunc_7b_magic.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void bad_magic_uppercase_returns_not_farbfeld() @test
{
    char[] data = $embed("data/bad_magic_upper.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void bad_magic_first_byte_returns_not_farbfeld() @test
{
    char[] data = $embed("data/bad_magic_first.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void bad_magic_last_byte_returns_not_farbfeld() @test
{
    char[] data = $embed("data/bad_magic_last.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void bad_magic_bmp_returns_not_farbfeld() @test
{
    char[] data = $embed("data/bad_magic_bmp.ff");
    test::@error(ff::decode(mem, data), ff::NOT_FARBFELD);
}

fn void truncated_8b_magic_only_returns_eof() @test
{
    char[] data = $embed("data/trunc_8b_magic_only.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void truncated_9b_width_1b_returns_eof() @test
{
    char[] data = $embed("data/trunc_9b_width_1b.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void truncated_11b_width_3b_returns_eof() @test
{
    char[] data = $embed("data/trunc_11b_width_3b.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void truncated_12b_missing_height_returns_eof() @test
{
    char[] data = $embed("data/trunc_12b_no_height.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void truncated_13b_height_1b_returns_eof() @test
{
    char[] data = $embed("data/trunc_13b_height_1b.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void truncated_15b_height_3b_returns_eof() @test
{
    char[] data = $embed("data/trunc_15b_height_3b.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void valid_1x1_decodes() @test
{
    char[] data = $embed("data/valid_1x1.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 8);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0x0102);
    test::eq(px[0][1], (ushort) 0x0304);
    test::eq(px[0][2], (ushort) 0x0506);
    test::eq(px[0][3], (ushort) 0x0708);
}

fn void info_bitstruct_flags_zero_initialized() @test
{
    char[] data = $embed("data/valid_1x1.ff");
    test::eq(poison_stack(), (char) 0xFF);

    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    test::eq(img.is_hdr, false);
    test::eq(img.is_iphone_png, false);
    test::@check(img.anim == null);
}

fn void trailing_bytes_ignored() @test
{
    char[] data = $embed("data/valid_1x1_trailing.ff");
    GfxImage img = ff::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 8);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0x0102);
    test::eq(px[0][1], (ushort) 0x0304);
    test::eq(px[0][2], (ushort) 0x0506);
    test::eq(px[0][3], (ushort) 0x0708);
}

fn void test_probe_and_cursor_preservation() @test
{
    char[] valid = $embed("data/valid_1x1.ff");
    char[] magic_only = $embed("data/trunc_8b_magic_only.ff");
    char[] empty = $embed("data/empty.ff");
    char[] trunc7 = $embed("data/trunc_7b_magic.ff");
    char[] bad_upper = $embed("data/bad_magic_upper.ff");
    char[] bad_last = $embed("data/bad_magic_last.ff");

    ByteReader r;
    r.init(valid);
    test::eq(ff::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    // Non-zero starting cursor preserved on match
    char[64] prefixed;
    prefixed[4 : valid.len] = valid[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(ff::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);

    // Non-zero starting cursor preserved on mismatch
    prefixed[4 : bad_last.len] = bad_last[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(ff::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 4);

    r.init(magic_only);
    test::eq(ff::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    r.init(empty);
    test::eq(ff::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(trunc7);
    test::eq(ff::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad_upper);
    test::eq(ff::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);
}

fn void read_valid_file_from_disk() @test
{
    GfxImage img = ff::read(mem, "test/farbfeld/data/valid_1x1.ff")!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    test::eq(img.width, 1);
    test::eq(img.height, 1);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0x0102);
    test::eq(px[0][1], (ushort) 0x0304);
    test::eq(px[0][2], (ushort) 0x0506);
    test::eq(px[0][3], (ushort) 0x0708);
}

fn void read_missing_file_returns_not_found() @test
{
    test::@error(ff::read(mem, "test/farbfeld/data/does_not_exist.ff"), io::FILE_NOT_FOUND);
}

fn void generic_api_load_from_memory_dispatches_to_farbfeld() @test
{
    char[] data = $embed("data/valid_1x1.ff");
    GfxImage img = image::load_from_memory(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::@check(img.anim == null);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0x0102);
    test::eq(px[0][1], (ushort) 0x0304);
    test::eq(px[0][2], (ushort) 0x0506);
    test::eq(px[0][3], (ushort) 0x0708);
}

fn void generic_api_load_file_dispatches_to_farbfeld() @test
{
    GfxImage img = image::load(mem, "test/farbfeld/data/valid_1x1.ff")!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
}

fn void generic_api_load_from_stream_at_nonzero_offset() @test
{
    char[] valid = $embed("data/valid_1x1.ff");
    char[64] prefixed;
    prefixed[4 : valid.len] = valid[..];

    ByteReader r;
    r.init(&prefixed);
    r.seek(4)!!;

    GfxImage img = image::load_from_stream(mem, &r)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.FARBFELD);
    test::eq(img.width, 1);
    test::eq(img.height, 1);

    Rgba16 *px = (Rgba16*) img.data.ptr;
    test::eq(px[0][0], (ushort) 0x0102);
    test::eq(px[0][1], (ushort) 0x0304);
    test::eq(px[0][2], (ushort) 0x0506);
    test::eq(px[0][3], (ushort) 0x0708);
}
