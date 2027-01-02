module test::jpg::corrupt_streams;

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

fn void truncated_mid_dqt_returns_eof() @test
{
    char[] data = $embed("data/err_trunc_dqt.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void truncated_mid_dht_returns_eof() @test
{
    char[] data = $embed("data/err_trunc_dht.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void truncated_mid_sof_returns_eof() @test
{
    char[] data = $embed("data/err_trunc_sof.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void truncated_mid_sos_returns_eof() @test
{
    char[] data = $embed("data/err_trunc_sos.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void truncated_mid_com_rejected() @test
{
    char[] data = $embed("data/err_trunc_com.jpg");
    assert_decode_rejected(data, "truncated COM segment");
}

fn void truncated_mid_app_rejected() @test
{
    char[] data = $embed("data/err_trunc_app.jpg");
    assert_decode_rejected(data, "truncated APP1 segment");
}

fn void truncated_entropy_without_eoi_returns_eof() @test
{
    char[] data = $embed("data/err_trunc_entropy_no_eoi.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void duplicate_sof0_rejected() @test
{
    char[] data = $embed("data/err_duplicate_sof.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void sos_scan_n_zero_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/err_sos_scan_n_0.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void sos_scan_n_gt_img_n_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/err_sos_scan_n_gt_img_n.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void prog_sos_spec_start_gt_63_returns_bad_sos() @test
{
    char[] data = $embed("data/err_prog_sos_ss_gt_63.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void prog_sos_spec_end_gt_63_returns_bad_sos() @test
{
    char[] data = $embed("data/err_prog_sos_se_gt_63.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void prog_sos_spec_start_gt_spec_end_returns_bad_sos() @test
{
    char[] data = $embed("data/err_prog_sos_ss_gt_se.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void prog_sos_succ_low_14_returns_bad_sos() @test
{
    char[] data = $embed("data/err_prog_sos_al_14.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void prog_interleaved_ac_scan_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/err_prog_interleaved_ac.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void prog_merged_dc_and_ac_scan_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/err_prog_merged_dc_ac.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void invalid_huffman_code_in_dc_returns_bad_huffman_code() @test
{
    char[] data = $embed("data/err_huff_invalid_dc_code.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_HUFFMAN_CODE);
}

fn void invalid_huffman_code_in_ac_returns_bad_huffman_code() @test
{
    char[] data = $embed("data/err_huff_invalid_ac_code.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_HUFFMAN_CODE);
}

fn void empty_dht_zero_symbols_returns_bad_huffman_code() @test
{
    char[] data = $embed("data/err_empty_dht_decode.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_HUFFMAN_CODE);
}

fn void baseline_dc_symbol_16_returns_bad_huffman_code() @test
{
    char[] data = $embed("data/err_baseline_dc_sym_16.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_HUFFMAN_CODE);
}

fn void progressive_dc_symbol_16_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/err_prog_dc_sym_16.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void progressive_ac_refinement_s2_returns_bad_huffman_code() @test
{
    char[] data = $embed("data/err_prog_ac_refine_s2.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_HUFFMAN_CODE);
}

fn void progressive_dc_short_overflow_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/err_prog_dc_short_overflow.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}
