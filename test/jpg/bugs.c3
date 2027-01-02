module test::jpg::bugs;

import std::io;
import std::gfx::image;
import std::gfx::image::jpg @public;

fn void assert_decode_rejected(char[] data, String label) @local
{
    GfxImage? res = jpg::decode(mem, data);
    if (try img = res)
    {
        img.destroy();
        test::@check(false, "expected decode error for %s, but succeeded (%dx%d, channel=%s)",
            label, img.width, img.height, img.channel);
    }
}

// BUG-1: src/decoders/jpeg.c3:299,345,1143,1146,1154 uses `&jpeg.huff_dc + hd` / `&jpeg.huff_ac + ha`
// (pointer-to-array Huffman[4]* arithmetic, stride ~6.7 KB) instead of `&jpeg.huff_dc[hd]` / `&jpeg.huff_ac[ha]`.
// Chroma tables at th=1 clobber huff_ac[0]/dequant/fast_ac; th=2 smashes past Jpeg on the stack.
fn void bug1_huffman_table_index_1_does_not_corrupt_struct() @test
{
    char[] data = $embed("data/valid_1x1_ycbcr444.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 245);
    test::eq(img.data[1], (char) 187);
    test::eq(img.data[2], (char) 150);
}

// BUG-1 (th=2): Defining/using Huffman table ID 2 smashes stack if `&jpeg.huff_ac + 2` is used.
fn void bug1_huffman_table_index_2_does_not_smash_stack() @test
{
    char[] data = $embed("data/valid_8x8_ycbcr444_huff_table2.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data[0], (char) 160);
    test::eq(img.data[1], (char) 160);
    test::eq(img.data[2], (char) 160);
}

// BUG-2: src/decoders/jpeg.c3:349 computes `w2 * y2 * x2` instead of `w2 * y2 + x2`,
// causing massive OOB slice access on any interleaved JPEG with x2 >= 8 && y2 >= 8.
fn void bug2_interleaved_block_offset_adds_x2() @test
{
    char[] data = $embed("data/valid_16x16_ycbcr444_quads.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    sz br = (12 * 16 + 12) * 3;
    test::eq(img.data[br + 0], (char) 237);
    test::eq(img.data[br + 1], (char) 228);
    test::eq(img.data[br + 2], (char) 135);
}

// BUG-3 & BUG-7: load() (src/decoders/jpeg.c3:48-68) returns empty image.data / UNKNOWN depth /
// succeeds on !decode_image, and free_components() (:1056) uses `i > ncomp` (never frees).
fn void bug3_load_populates_data_depth_and_frees_components() @test
{
    char[] data = $embed("data/valid_1x1_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.data.len, 1);
    test::eq(img.data[0], (char) 180);
}

// BUG-4: idct_block() (src/decoders/jpeg.c3:1456) executes `o = o[out_stride..]` at the end of
// row i=7, slicing out-of-bounds on the bottom-right block whenever w2 >= 16.
fn void bug4_idct_block_width16_no_slice_oob() @test
{
    char[] data = $embed("data/valid_16x8_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.data[0], (char) 64);
    test::eq(img.data[8], (char) 200);
    test::eq(img.data[7 * 16 + 15], (char) 200);
}

// BUG-6: process_frame_header() (src/decoders/jpeg.c3:1047-1049) assigns `raw_coeff = maybe`
// instead of `maybe2` and slices `coeff` by byte count instead of short element count.
fn void bug6_progressive_raw_coeff_separate_allocation() @test
{
    char[] data = $embed("data/valid_8x8_prog_gray_dc_only.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.data[0], (char) 200);
    test::eq(img.data[63], (char) 200);
}

// BUG-8: process_scan_header() (src/decoders/jpeg.c3:822) checks `ls != 6 * 2 * jpeg.scan_n`
// instead of `6 + 2 * jpeg.scan_n`, rejecting every valid JPEG with BAD_SOS_LEN.
fn void bug8_sos_header_length_formula_uses_plus() @test
{
    char[] data = $embed("data/valid_1x1_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 1);
    test::eq(img.height, 1);
}

// BUG-9: process_frame_header() (src/decoders/jpeg.c3:979) hardcodes `v = 1 & 15` instead of `q & 15`.
// Invalid v=0 and v=5 silently pass as v=1, and valid 4:2:0 (v=2) fails to decode vertically.
fn void bug9_vertical_sampling_v_zero_rejected() @test
{
    char[] data = $embed("data/bad_v_zero.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void bug9_vertical_sampling_v_five_rejected() @test
{
    char[] data = $embed("data/bad_v_five.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

// BUG-10 & BUG-11: huff_decode() (:696-697) shifts by 2 instead of `s`, and
// extend_receive() (:750) omits `k &= BMASK[n]`, corrupting all multi-bit codes and DC/AC deltas.
fn void bug10_11_huffman_shift_and_extend_receive_mask() @test
{
    char[] data = $embed("data/valid_16x16_gray.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.data[0 * 16 + 0], (char) 32);
    test::eq(img.data[0 * 16 + 12], (char) 96);
    test::eq(img.data[12 * 16 + 0], (char) 160);
    test::eq(img.data[12 * 16 + 12], (char) 224);
}

// BUG-12: decode_block() (src/decoders/jpeg.c3:803) advances `k += 3` instead of `k += r`
// on the slow-path AC branch.
fn void bug12_slow_ac_run_advances_by_r_not_3() @test
{
    char[] data = $embed("data/valid_8x8_gray_slow_ac.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    char[8] expected = { 180, 172, 157, 138, 118, 99, 84, 76 };
    for (int x = 0; x < 8; x++)
    {
        test::eq(img.data[x], expected[x]);
    }
}

// BUG-13 & BUG-20: reset() (:264) sets `marker = 0` instead of `MARKER_NONE`, and
// skip_junk_at_end() (:237-249) fails to update `x = x2` on stuffed `0xFF 0x00`.
fn void bug13_20_reset_marker_none_and_skip_stuffed_junk() @test
{
    char[] data = $embed("data/valid_8x8_gray_trailing_stuffed_junk.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.data[0], (char) 150);
    test::eq(img.data[63], (char) 150);
}

// BUG-14 & BUG-15: decode_block_prog_ac() (:503) shifts `code_buffer <<= 2` instead of `<<= s`,
// and get_bit() (:473) reads `code_bits` instead of `code_buffer` (always returning 0).
fn void bug14_15_progressive_ac_shift_and_get_bit_refinement() @test
{
    char[] data = $embed("data/valid_8x8_prog_gray_dc_ac_refine.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.data[0], (char) 167);
    test::eq(img.data[7], (char) 155);
    test::eq(img.data[56], (char) 177);
    test::eq(img.data[63], (char) 164);
}

// BUG-16 & BUG-17: C3 evaluates `char << 20`, `char - 128`, and `3 * char + char` in 8-bit `char`.
// Bright 4:2:0 chroma (Cb=200, Cr=200 -> 3*200+200 = 800) overflows 8-bit char in resample_row_hv_2.
fn void bug16_17_ycbcr_and_resample_no_8bit_char_overflow() @test
{
    char[] data = $embed("data/valid_16x16_ycbcr420_bright_chroma.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    sz tl = (2 * 16 + 2) * 3;
    test::eq(img.data[tl + 0], (char) 151);
    test::eq(img.data[tl + 1], (char) 0);
    test::eq(img.data[tl + 2], (char) 178);
}

// BUG-18: process_marker() (:1110, :1127) evaluates `io::read_be_ushort(stream)! - 2` in unsigned
// 16-bit `ushort`, wrapping length=1 to 65535 and hitting io::EOF instead of rejecting as CORRUPT_JPEG.
fn void bug18_dqt_length_1_rejected_without_underflow() @test
{
    char[] data = $embed("data/bad_dqt_len_1.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void bug18_dht_length_1_rejected_without_underflow() @test
{
    char[] data = $embed("data/bad_dht_len_1.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

// BUG-19a: decode_header() (:892) returns success when `!process_marker(...)` returns false
// (e.g. DQT length mismatch), so SOI + bad DQT + EOI succeeds with an empty GfxImage instead of CORRUPT_JPEG.
fn void bug19_dqt_length_mismatch_rejected() @test
{
    char[] data = $embed("data/bad_dqt_len_mismatch.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

// BUG-19b: decode_header() (:896) has trailing `!` on `get_marker(jpeg, stream)!`,
// rethrowing io::EOF before `if (catch err = m2)` can return NO_SOF.
fn void bug19_padding_after_app0_without_sof_returns_no_sof() @test
{
    char[] data = $embed("data/app0_pad_no_sof.jpg");
    test::@error(jpg::decode(mem, data), jpg::NO_SOF);
}

// BUG-21: process_scan_header() (:857) checks `succ_high > 16` instead of `> 13`,
// and (:835) returns `false` on unmatched component ID (which load() treats as success).
fn void bug21_progressive_succ_high_14_returns_bad_sos() @test
{
    char[] data = $embed("data/bad_prog_sos_succ_high_14.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void bug21_unmatched_sos_component_id_rejected() @test
{
    char[] data = $embed("data/bad_sos_comp_id.jpg");
    assert_decode_rejected(data, "SOS referencing unknown component ID 99");
}

// BUG-22: decode_block() (:766) checks 32-bit `int` overflow instead of 16-bit `short` range
// for `dc * dequant[0]` (200 * 255 = 51000 overflows signed short).
fn void bug22_dc_times_dequant_short_overflow_rejected() @test
{
    char[] data = $embed("data/bug22_dc_short_overflow.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}
