module test::jpg::entropy_and_markers;

import std::gfx::image;
import std::gfx::image::jpg @public;

fn void sof1_extended_sequential_rgb() @test
{
    char[] data = $embed("data/ent_sof1_8x8_rgb.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data[0], (char) 221);
    test::eq(img.data[1], (char) 180);
    test::eq(img.data[2], (char) 158);
}

fn void huffman_1bit_9bit_10bit_and_16bit_codes() @test
{
    char[] data = $embed("data/ent_huff_1_9_10_16bit.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);

    // Block 0 (1-bit code): 128
    test::eq(img.data[0], (char) 128);
    // Block 1 (9-bit FAST_BITS boundary): 153
    test::eq(img.data[10], (char) 153);
    // Block 2 (10-bit slow path): 191
    test::eq(img.data[20], (char) 191);
    // Block 3 (16-bit max length slow path): 53
    test::eq(img.data[28], (char) 53);
    test::eq(img.data[7 * 32 + 31], (char) 53);
}

fn void baseline_ac_zrl_and_k63_without_eob() @test
{
    char[] data = $embed("data/ent_ac_zrl_and_k63_no_eob.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    char[8] expected_r0 = { 149, 167, 155, 143, 169, 156, 145, 162 };
    char[8] expected_r7 = { 147, 129, 141, 153, 127, 140, 151, 134 };
    for (int x = 0; x < 8; x++)
    {
        test::eq(img.data[0 * 8 + x], expected_r0[x]);
        test::eq(img.data[7 * 8 + x], expected_r7[x]);
    }
}

fn void full_64_nonzero_coeffs_idct_bit_exact() @test
{
    char[] data = $embed("data/ent_full_64_coeffs_idct.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    char[8] expected_r0 = { 142, 125, 115, 164, 129, 141, 132, 138 };
    char[8] expected_r7 = { 140, 131, 135, 149, 145, 142, 148, 141 };
    for (int x = 0; x < 8; x++)
    {
        test::eq(img.data[0 * 8 + x], expected_r0[x]);
        test::eq(img.data[7 * 8 + x], expected_r7[x]);
    }
}

fn void negative_fast_and_slow_ac_coefficients() @test
{
    char[] data = $embed("data/ent_ac_negative_fast_and_slow.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    char[8] expected_r0 = { 73, 90, 117, 140, 153, 152, 143, 136 };
    char[8] expected_r7 = { 134, 142, 151, 153, 141, 117, 91, 75 };
    for (int x = 0; x < 8; x++)
    {
        test::eq(img.data[0 * 8 + x], expected_r0[x]);
        test::eq(img.data[7 * 8 + x], expected_r7[x]);
    }
}

fn void entropy_stream_byte_stuffing_ff00() @test
{
    char[] data = $embed("data/ent_byte_stuffing_ff00.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 8);
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[7 * 16 + 15], (char) 128);
}

fn void repeated_ff_fill_bytes_apps_and_empty_com() @test
{
    char[] data = $embed("data/ent_ff_fill_and_apps_empty_com.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 8);
    test::eq(img.data[0], (char) 70);
    test::eq(img.data[7 * 16 + 15], (char) 210);
}

fn void packed_dqt_dht_using_all_4_tables_simultaneously() @test
{
    char[] data = $embed("data/ent_packed_dqt_dht_all4_tables.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data[0], (char) 100);
    test::eq(img.data[1], (char) 50);
    test::eq(img.data[2], (char) 25);
}

fn void reordered_sos_scan_components() @test
{
    char[] data = $embed("data/ent_reordered_sos_components.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data[0], (char) 245);
    test::eq(img.data[1], (char) 187);
    test::eq(img.data[2], (char) 150);
}

fn void dri1_10_mcus_wraps_rst0_through_rst7_back_to_rst0() @test
{
    char[] data = $embed("data/ent_dri1_10mcus_rst_wrap.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 80);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);

    for (int mcu = 0; mcu < 10; mcu++)
    {
        char expected = (char) (20 + mcu * 24);
        test::eq(img.data[mcu * 8 + 4], expected);
    }
}

fn void dri_reset_to_zero_disables_restarts() @test
{
    char[] data = $embed("data/ent_dri_reset_to_zero.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 24);
    test::eq(img.height, 8);
    test::eq(img.data[0], (char) 50);
    test::eq(img.data[10], (char) 130);
    test::eq(img.data[20], (char) 210);
}

fn void dri1_interleaved_ycbcr420() @test
{
    char[] data = $embed("data/ent_dri1_interleaved_420.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.RGB);

    test::eq(img.data[0], (char) 41);
    test::eq(img.data[1], (char) 89);
    test::eq(img.data[2], (char) 137);

    sz m1 = (4 * 32 + 20) * 3;
    test::eq(img.data[m1 + 0], (char) 255);
    test::eq(img.data[m1 + 1], (char) 172);
    test::eq(img.data[m1 + 2], (char) 150);
}

fn void idct_dc_large_positive_and_negative_clamp_without_short_overflow() @test
{
    char[] data = $embed("data/ent_idct_dc_large_clamp.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 8);
    // d[0] = +10000 (> 8191): must clamp to 255, not wrap 16-bit short to negative!
    test::eq(img.data[0], (char) 255);
    // d[0] = -10000 (< -8192): must clamp to 0!
    test::eq(img.data[7 * 16 + 15], (char) 0);
}

fn void progressive_eobn_runs_zrl_negative_refinement_and_dri() @test
{
    char[] data = $embed("data/ent_prog_eobn_zrl_dri.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);

    test::eq(img.data[0], (char) 140);
    test::eq(img.data[10], (char) 148);
    test::eq(img.data[20], (char) 118);
    test::eq(img.data[28], (char) 109);
    test::eq(img.data[7 * 32 + 31], (char) 113);
}

fn void ac_overrun_uses_dezigzag_padding_safely() @test
{
    char[] data = $embed("data/edge_ac_overrun_dezigzag_pad.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.data[0], (char) 128);
    test::eq(img.data[63], (char) 128);
}

fn void premature_eoi_mid_scan_terminates_cleanly() @test
{
    char[] data = $embed("data/edge_premature_eoi_mid_scan.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 8);
    test::eq(img.data[0], (char) 200);
    test::eq(img.data[7 * 16 + 15], (char) 169);
}
