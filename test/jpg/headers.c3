module test::jpg::headers;

import std::io;
import std::gfx::image;
import std::gfx::image::jpg @public;

fn char poison_stack() @noinline @local
{
    char[4096] buf;
    for (sz i = 0; i < buf.len; i++)
    {
        buf[i] = 0xFF;
    }
    return buf[0] & buf[4095];
}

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

fn void test_probe_and_cursor_preservation() @test
{
    char[] valid = $embed("data/valid_1x1_gray.jpg");
    char[] ff_prefixed = $embed("data/valid_ff_prefix_1x1_gray.jpg");
    char[] empty = $embed("data/empty.jpg");
    char[] trunc_1b = $embed("data/trunc_1b_ff.jpg");
    char[] bad_png = $embed("data/bad_magic_png.jpg");
    char[] bad_bmp = $embed("data/bad_magic_bmp.jpg");

    ByteReader r;
    r.init(valid);
    test::eq(jpg::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    // Non-zero starting cursor preserved after probe
    char[512] prefixed;
    prefixed[4 : valid.len] = valid[..];
    r.init(&prefixed);
    r.seek(4)!!;
    test::eq(jpg::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 4);

    // Repeated 0xFF fill bytes before SOI are accepted
    r.init(ff_prefixed);
    test::eq(jpg::test(&r)!!, true);
    test::eq(r.cursor()!!, (long) 0);

    r.init(empty);
    test::eq(jpg::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(trunc_1b);
    test::eq(jpg::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad_png);
    test::eq(jpg::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);

    r.init(bad_bmp);
    test::eq(jpg::test(&r)!!, false);
    test::eq(r.cursor()!!, (long) 0);
}

fn void empty_input_returns_eof() @test
{
    char[] data = $embed("data/empty.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void truncated_1b_ff_returns_eof() @test
{
    char[] data = $embed("data/trunc_1b_ff.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void bad_magic_png_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_magic_png.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void bad_magic_bmp_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_magic_bmp.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void soi_only_returns_eof() @test
{
    char[] data = $embed("data/soi_only.jpg");
    test::@error(jpg::decode(mem, data), io::EOF);
}

fn void soi_followed_by_non_marker_returns_expected_marker() @test
{
    char[] data = $embed("data/soi_pad_no_sof.jpg");
    test::@error(jpg::decode(mem, data), jpg::EXPECTED_MARKER);
}

fn void unknown_marker_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/unknown_marker.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void bad_sof_len_short_returns_bad_sof_len() @test
{
    char[] data = $embed("data/bad_sof_len_short.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOF_LEN);
}

fn void bad_sof_len_mismatch_returns_bad_sof_len() @test
{
    char[] data = $embed("data/bad_sof_len_mismatch.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOF_LEN);
}

fn void precision_12bit_returns_unsupported_depth() @test
{
    char[] data = $embed("data/bad_precision_12.jpg");
    test::@error(jpg::decode(mem, data), image::UNSUPPORTED_DEPTH);
}

fn void component_count_2_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_comp_count_2.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void sampling_factor_h_zero_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_h_zero.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void sampling_factor_h_five_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_h_five.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void fractional_subsampling_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_subsampling_fractional.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void quant_table_id_4_returns_corrupt_jpeg() @test
{
    char[] data = $embed("data/bad_tq_4.jpg");
    test::@error(jpg::decode(mem, data), jpg::CORRUPT_JPEG);
}

fn void bad_dqt_type_returns_bad_dqt_type() @test
{
    char[] data = $embed("data/bad_dqt_type.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DQT_TYPE);
}

fn void bad_dqt_table_returns_bad_dqt_table() @test
{
    char[] data = $embed("data/bad_dqt_table.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DQT_TABLE);
}

fn void bad_dht_class_returns_bad_dht_header() @test
{
    char[] data = $embed("data/bad_dht_tc.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DHT_HEADER);
}

fn void bad_dht_table_id_returns_bad_dht_header() @test
{
    char[] data = $embed("data/bad_dht_th.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DHT_HEADER);
}

fn void bad_dht_symbol_count_257_returns_bad_dht_header() @test
{
    char[] data = $embed("data/bad_dht_n_257.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DHT_HEADER);
}

fn void bad_dht_code_lengths_returns_bad_code_lengths() @test
{
    char[] data = $embed("data/bad_dht_code_lengths.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_CODE_LENGTHS);
}

fn void bad_dri_len_returns_bad_dri_len() @test
{
    char[] data = $embed("data/bad_dri_len.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DRI_LEN);
}

fn void bad_com_len_returns_bad_com_len() @test
{
    char[] data = $embed("data/bad_com_len.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_COM_LEN);
}

fn void bad_app_len_returns_bad_app_len() @test
{
    char[] data = $embed("data/bad_app_len.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_APP_LEN);
}

fn void bad_sos_len_returns_bad_sos_len() @test
{
    char[] data = $embed("data/bad_sos_len.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS_LEN);
}

fn void bad_sos_dc_huff_returns_bad_dc_huff() @test
{
    char[] data = $embed("data/bad_sos_dc_huff.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DC_HUFF);
}

fn void bad_sos_ac_huff_returns_bad_ac_huff() @test
{
    char[] data = $embed("data/bad_sos_ac_huff.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_AC_HUFF);
}

fn void bad_sos_baseline_spec_start_returns_bad_sos() @test
{
    char[] data = $embed("data/bad_sos_spec_start.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void bad_sos_baseline_succ_returns_bad_sos() @test
{
    char[] data = $embed("data/bad_sos_succ.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_SOS);
}

fn void bad_dnl_len_returns_bad_dnl_len() @test
{
    char[] data = $embed("data/bad_dnl_len.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DNL_LEN);
}

fn void bad_dnl_height_returns_bad_dnl_height() @test
{
    char[] data = $embed("data/bad_dnl_height.jpg");
    test::@error(jpg::decode(mem, data), jpg::BAD_DNL_HEIGHT);
}

fn void valid_dnl_marker_accepted() @test
{
    char[] data = $embed("data/valid_dnl.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.JPEG);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 1);
    test::eq(img.data[0], (char) 180);
}

fn void valid_com_marker_skipped() @test
{
    char[] data = $embed("data/valid_8x8_gray_with_com.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data[0], (char) 170);
}

fn void info_metadata_and_flags_initialized() @test
{
    char[] data = $embed("data/valid_1x1_gray.jpg");
    test::eq(poison_stack(), (char) 0xFF);

    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.JPEG);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.is_hdr, false);
    test::eq(img.is_iphone_png, false);
    test::@check(img.anim == null);
}

fn void read_valid_file_from_disk() @test
{
    GfxImage img = jpg::read(mem, "test/jpg/data/valid_1x1_gray.jpg")!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.JPEG);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 1);
    test::eq(img.data[0], (char) 180);
}

fn void read_missing_file_returns_not_found() @test
{
    test::@error(jpg::read(mem, "test/jpg/data/does_not_exist.jpg"), io::FILE_NOT_FOUND);
}

fn void load_from_memory_dispatch() @test
{
    char[] data = $embed("data/valid_1x1_gray.jpg");
    GfxImage img = image::load_from_memory(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.JPEG);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data[0], (char) 180);
}

fn void missing_sos_rejected() @test
{
    char[] data = $embed("data/missing_sos.jpg");
    assert_decode_rejected(data, "SOF0 with EOI and no SOS");
}
