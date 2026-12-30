module test::farbfeld::bugs;

import std::io;
import std::gfx::image;
import std::gfx::image::ff @public;

// =========================================================================
// BUG-1: src/decoders/farbfeld.c3:47-57 allocates `data` via
// `alloc::new_array_try(alloc, char, alloc_size)!` without
// `defer catch alloc::free(alloc, data);`, leaking the entire pixel buffer
// whenever `io::read_be_ushort(stream)!` fails on truncated pixel data.
// =========================================================================

fn void bug1_truncated_1x1_0px_returns_eof_without_leak() @test
{
    char[] data = $embed("data/bug1_trunc_1x1_0px.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void bug1_truncated_1x1_1b_mid_channel_returns_eof_without_leak() @test
{
    char[] data = $embed("data/bug1_trunc_1x1_1b.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void bug1_truncated_1x1_6b_missing_alpha_returns_eof_without_leak() @test
{
    char[] data = $embed("data/bug1_trunc_1x1_6b_no_alpha.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void bug1_truncated_1x1_7b_missing_last_byte_returns_eof_without_leak() @test
{
    char[] data = $embed("data/bug1_trunc_1x1_7b_half_alpha.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

fn void bug1_truncated_2x2_after_row0_returns_eof_without_leak() @test
{
    char[] data = $embed("data/bug1_trunc_2x2_after_row0.ff");
    test::@error(ff::decode(mem, data), io::EOF);
}

// =========================================================================
// BUG-2: src/decoders/farbfeld.c3:33-40 casts 32-bit BE unsigned width/height
// to signed `int` before checking `<= 0`. Per the Farbfeld spec, width and
// height are unsigned 32-bit integers, so values >= 0x80000000 exceed
// MAX_DIMENSIONS and must return DIMENSIONS_TOO_LARGE, not INVALID_DIMENSIONS.
// =========================================================================

fn void bug2_width_0x80000000_returns_dimensions_too_large() @test
{
    char[] data = $embed("data/bug2_dim_width_0x80000000.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void bug2_width_u32_max_returns_dimensions_too_large() @test
{
    char[] data = $embed("data/bug2_dim_width_0xffffffff.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void bug2_height_0x80000000_returns_dimensions_too_large() @test
{
    char[] data = $embed("data/bug2_dim_height_0x80000000.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}

fn void bug2_height_u32_max_returns_dimensions_too_large() @test
{
    char[] data = $embed("data/bug2_dim_height_0xffffffff.ff");
    test::@error(ff::decode(mem, data), image::DIMENSIONS_TOO_LARGE);
}
