module test::gif::animation;

import std::io;
import std::time;
import std::gfx::image;
import std::gfx::image::gif @public;

fn void check_px(char[] raw, int width, int x, int y, char r, char g, char b, char a) @local
{
    sz off = ((sz) y * width + x) * 4;
    test::eq(raw[off + 0], r);
    test::eq(raw[off + 1], g);
    test::eq(raw[off + 2], b);
    test::eq(raw[off + 3], a);
}

// =========================================================================
// Playback, details(), loop counts, reset(), lifecycle, disk streaming
// =========================================================================

fn void two_frames_default_loop_count_and_reset() @test
{
    char[] data = $embed("data/anim_2frames_basic.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.GIF);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::@check(img.anim != null);

    // img.data holds frame 0 (solid Red) independently of anim canvas
    test::eq(img.data.len, 16);
    for (int y = 0; y < 2; y++)
    {
        for (int x = 0; x < 2; x++)
        {
            check_px(img.data, 2, x, y, 0xFF, 0x00, 0x00, 0xFF);
        }
    }

    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 1);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        GfxAnimFrame f0 = img.anim.next()!!;
        test::eq(f0.show_for, time::ms(100));
        test::eq(f0.frame.as(Gray8).len, 16);
        for (int i = 0; i < 4; i++)
        {
            test::eq(f0.frame.as(Rgba8)[i][0], (char) 0xFF);
            test::eq(f0.frame.as(Rgba8)[i][1], (char) 0x00);
            test::eq(f0.frame.as(Rgba8)[i][2], (char) 0x00);
            test::eq(f0.frame.as(Rgba8)[i][3], (char) 0xFF);
        }

        GfxAnimFrame f1 = img.anim.next()!!;
        test::eq(f1.show_for, time::ms(50));
        test::eq(f1.frame.as(Gray8).len, 16);
        for (int i = 0; i < 4; i++)
        {
            test::eq(f1.frame.as(Rgba8)[i][0], (char) 0x00);
            test::eq(f1.frame.as(Rgba8)[i][1], (char) 0xFF);
            test::eq(f1.frame.as(Rgba8)[i][2], (char) 0x00);
            test::eq(f1.frame.as(Rgba8)[i][3], (char) 0xFF);
        }

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

fn void netscape20_infinite_loop_zero() @test
{
    char[] data = $embed("data/anim_netscape_infinite.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 0);

    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.show_for, time::ms(40));
    check_px(f0.frame.as(Gray8), 1, 0, 0, 0xFF, 0x00, 0x00, 0xFF);

    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.show_for, time::ms(60));
    check_px(f1.frame.as(Gray8), 1, 0, 0, 0x00, 0xFF, 0x00, 0xFF);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

fn void netscape20_finite_loop_count() @test
{
    char[] data = $embed("data/anim_netscape_repeat2.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 3);
}

fn void animexts10_loop_count_after_frame0() @test
{
    char[] data = $embed("data/anim_animexts_repeat4.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 5);
}

fn void static_single_frame_with_netscape_has_null_anim() @test
{
    char[] data = $embed("data/anim_static_with_netscape.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim == null);
    check_px(img.data, 1, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
}

fn void read_animated_gif_from_disk_streams_and_closes_cleanly() @test
{
    GfxImage img = gif::read(mem, "test/gif/data/anim_2frames_basic.gif")!!;
    defer img.destroy();

    test::@check(img.anim != null);
    test::eq(img.anim.details().frame_count, 2);

    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);

    GfxAnimFrame f1 = img.anim.next()!!;
    check_px(f1.frame.as(Gray8), 2, 0, 0, 0x00, 0xFF, 0x00, 0xFF);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);

    img.anim.reset()!!;
    GfxAnimFrame replay0 = img.anim.next()!!;
    check_px(replay0.frame.as(Gray8), 2, 1, 1, 0xFF, 0x00, 0x00, 0xFF);
}

fn void destroy_without_calling_next_and_double_destroy_safe() @test
{
    char[] data = $embed("data/anim_2frames_basic.gif");
    GfxImage img = gif::decode(mem, data)!!;
    test::@check(img.anim != null);

    img.destroy();
    img.destroy();
}

// =========================================================================
// Disposal methods (0, 1, 2, 3, unknown) & per-frame state isolation
// =========================================================================

fn void dispose_0_and_1_keep_previous_pixels_with_transparency() @test
{
    char[] data = $embed("data/anim_dispose_keep_3x3.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    test::eq(img.anim.details().frame_count, 3);

    // Frame 0: all (0x10, 0x20, 0x30)
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.show_for, time::ms(20));
    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            check_px(f0.frame.as(Gray8), 3, x, y, 0x10, 0x20, 0x30, 0xFF);
        }
    }

    // Frame 1: (1,0)=Red, (2,1)=Green, transparent pixels preserve Frame 0
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.show_for, time::ms(30));
    check_px(f1.frame.as(Gray8), 3, 1, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f1.frame.as(Gray8), 3, 2, 0, 0x10, 0x20, 0x30, 0xFF);
    check_px(f1.frame.as(Gray8), 3, 1, 1, 0x10, 0x20, 0x30, 0xFF);
    check_px(f1.frame.as(Gray8), 3, 2, 1, 0x00, 0xFF, 0x00, 0xFF);

    // Frame 2: (0,2)=Blue, Frame 0 & 1 pixels still intact
    GfxAnimFrame f2 = img.anim.next()!!;
    test::eq(f2.show_for, time::ms(40));
    check_px(f2.frame.as(Gray8), 3, 1, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f2.frame.as(Gray8), 3, 2, 1, 0x00, 0xFF, 0x00, 0xFF);
    check_px(f2.frame.as(Gray8), 3, 0, 2, 0x00, 0x00, 0xFF, 0xFF);
    check_px(f2.frame.as(Gray8), 3, 2, 2, 0x10, 0x20, 0x30, 0xFF);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

fn void dispose_2_background_opaque_vs_transparent() @test
{
    char[] data = $embed("data/anim_dispose_bg_3x1.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    // Frame 0: [Blue, Red, Blue]
    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 3, 0, 0, 0x00, 0x00, 0xFF, 0xFF);
    check_px(f0.frame.as(Gray8), 3, 1, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f0.frame.as(Gray8), 3, 2, 0, 0x00, 0x00, 0xFF, 0xFF);

    // Frame 1: F0 rect (1,0) restored to opaque Blue, (0,0) painted Green -> [Green, Blue, Blue]
    GfxAnimFrame f1 = img.anim.next()!!;
    check_px(f1.frame.as(Gray8), 3, 0, 0, 0x00, 0xFF, 0x00, 0xFF);
    check_px(f1.frame.as(Gray8), 3, 1, 0, 0x00, 0x00, 0xFF, 0xFF);
    check_px(f1.frame.as(Gray8), 3, 2, 0, 0x00, 0x00, 0xFF, 0xFF);

    // Frame 2: F1 had transparency -> F1 rect (0,0) cleared to transparent, (2,0) painted Red
    GfxAnimFrame f2 = img.anim.next()!!;
    check_px(f2.frame.as(Gray8), 3, 0, 0, 0x00, 0x00, 0x00, 0x00);
    check_px(f2.frame.as(Gray8), 3, 1, 0, 0x00, 0x00, 0xFF, 0xFF);
    check_px(f2.frame.as(Gray8), 3, 2, 0, 0xFF, 0x00, 0x00, 0xFF);
}

fn void dispose_3_restore_to_previous_and_consecutive_with_reset() @test
{
    char[] data = $embed("data/anim_dispose_prev_consecutive_3x3.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    char[3][4] pal4 = {
        { 0x10, 0x20, 0x30 },
        { 0xFF, 0x00, 0x00 },
        { 0x00, 0xFF, 0x00 },
        { 0x00, 0x00, 0xFF },
    };
    int[9] base = { 0, 1, 2, 3, 0, 1, 2, 3, 0 };

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: base pattern
        GfxAnimFrame f0 = img.anim.next()!!;
        for (int i = 0; i < 9; i++)
        {
            int idx = base[i];
            check_px(f0.frame.as(Gray8), 3, i % 3, i / 3, pal4[idx][0], pal4[idx][1], pal4[idx][2], 0xFF);
        }

        // Frame 1 (dispose=3): (0..1, 0..1) painted Red
        GfxAnimFrame f1 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                int idx = (x < 2 && y < 2) ? 1 : base[y * 3 + x];
                check_px(f1.frame.as(Gray8), 3, x, y, pal4[idx][0], pal4[idx][1], pal4[idx][2], 0xFF);
            }
        }

        // Frame 2 (dispose=3): (0..1, 0..1) restored to base, (1..2, 1..2) painted Green
        GfxAnimFrame f2 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                int idx = (x >= 1 && y >= 1) ? 2 : base[y * 3 + x];
                check_px(f2.frame.as(Gray8), 3, x, y, pal4[idx][0], pal4[idx][1], pal4[idx][2], 0xFF);
            }
        }

        // Frame 3: (1..2, 1..2) restored to base, (2, 0) painted Blue
        GfxAnimFrame f3 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                int idx = (x == 2 && y == 0) ? 3 : base[y * 3 + x];
                check_px(f3.frame.as(Gray8), 3, x, y, pal4[idx][0], pal4[idx][1], pal4[idx][2], 0xFF);
            }
        }

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

fn void dispose_3_on_frame0_falls_back_to_background() @test
{
    char[] data = $embed("data/anim_dispose_prev_on_frame0.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f0.frame.as(Gray8), 2, 1, 0, 0xFF, 0x00, 0x00, 0xFF);

    // Frame 0 had dispose=3 with no prior frame -> falls back to dispose=2 (Blue bg)
    GfxAnimFrame f1 = img.anim.next()!!;
    check_px(f1.frame.as(Gray8), 2, 0, 0, 0x00, 0x00, 0xFF, 0xFF);
    check_px(f1.frame.as(Gray8), 2, 1, 0, 0x00, 0xFF, 0x00, 0xFF);
}

fn void gce_state_does_not_leak_to_frame_without_gce() @test
{
    char[] data = $embed("data/anim_gce_no_leak.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    // Frame 0: delay=70ms, transparent=1 -> [Transparent, Green]
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.show_for, time::ms(70));
    check_px(f0.frame.as(Gray8), 2, 0, 0, 0x00, 0x00, 0x00, 0x00);
    check_px(f0.frame.as(Gray8), 2, 1, 0, 0x00, 0xFF, 0x00, 0xFF);

    // Frame 1 has NO GCE -> delay=0ms, index 1 must be opaque Red (not transparent!)
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.show_for, time::ms(0));
    check_px(f1.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f1.frame.as(Gray8), 2, 1, 0, 0x00, 0x00, 0xFF, 0xFF);
}

fn void per_frame_lct_interlaced_subrect_and_revert_to_gct() @test
{
    char[] data = $embed("data/anim_lct_interlaced_subrect.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    char[3][4] pal_lct = {
        { 0xAA, 0xBB, 0xCC },
        { 0x12, 0x34, 0x56 },
        { 0xFE, 0xDC, 0xBA },
        { 0x01, 0x02, 0x03 },
    };

    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 4, 0, 0, 0x10, 0x20, 0x30, 0xFF);

    // Frame 1: interlaced 2x8 sub-rect at x=1..2 using pal_lct
    GfxAnimFrame f1 = img.anim.next()!!;
    for (int y = 0; y < 8; y++)
    {
        check_px(f1.frame.as(Gray8), 4, 0, y, 0x10, 0x20, 0x30, 0xFF);
        check_px(f1.frame.as(Gray8), 4, 3, y, 0x10, 0x20, 0x30, 0xFF);
        for (int lx = 0; lx < 2; lx++)
        {
            int idx = (y + lx) % 4;
            check_px(f1.frame.as(Gray8), 4, 1 + lx, y, pal_lct[idx][0], pal_lct[idx][1], pal_lct[idx][2], 0xFF);
        }
    }

    // Frame 2: reverts to GCT, paints (0, 0) Red
    GfxAnimFrame f2 = img.anim.next()!!;
    check_px(f2.frame.as(Gray8), 4, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f2.frame.as(Gray8), 4, 1, 0, 0xAA, 0xBB, 0xCC, 0xFF);
}

fn void unknown_disposal_values_4_and_7_treated_as_keep() @test
{
    char[] data = $embed("data/anim_unknown_disposal_4_7.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f0.frame.as(Gray8), 2, 1, 0, 0x00, 0xFF, 0x00, 0xFF);

    GfxAnimFrame f1 = img.anim.next()!!;
    check_px(f1.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f1.frame.as(Gray8), 2, 1, 0, 0x00, 0x00, 0xFF, 0xFF);

    GfxAnimFrame f2 = img.anim.next()!!;
    check_px(f2.frame.as(Gray8), 2, 0, 0, 0x00, 0xFF, 0x00, 0xFF);
    check_px(f2.frame.as(Gray8), 2, 1, 0, 0x00, 0x00, 0xFF, 0xFF);
}

fn void zero_sized_subrect_frames_with_dispose_2_and_3() @test
{
    char[] data = $embed("data/anim_zero_subrects_dispose.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.anim.details().frame_count, 4);

    img.anim.next()!!; // F0: all Red
    img.anim.next()!!; // F1: w=0, dispose=2
    img.anim.next()!!; // F2: h=0, dispose=3
    GfxAnimFrame f3 = img.anim.next()!!;
    check_px(f3.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(f3.frame.as(Gray8), 2, 1, 1, 0x00, 0xFF, 0x00, 0xFF);
    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

// =========================================================================
// Safety, mid-stream error recovery, malformed extensions & deep LZW runs
// =========================================================================

fn void corrupt_frame1_oob_descriptor_recovers_on_reset() @test
{
    char[] data = $embed("data/anim_corrupt_f1_oob_desc.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);

    test::@error(img.anim.next(), gif::CORRUPT_GIF);

    // Reset must recover cleanly and replay frame 0
    img.anim.reset()!!;
    GfxAnimFrame replay0 = img.anim.next()!!;
    check_px(replay0.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    check_px(replay0.frame.as(Gray8), 2, 1, 0, 0x00, 0xFF, 0x00, 0xFF);
}

fn void corrupt_frame1_bad_lzw_cs_recovers_on_reset() @test
{
    char[] data = $embed("data/anim_corrupt_f1_bad_lzw.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    img.anim.next()!!;
    test::@error(img.anim.next(), gif::CORRUPT_GIF);

    img.anim.reset()!!;
    GfxAnimFrame replay0 = img.anim.next()!!;
    check_px(replay0.frame.as(Gray8), 2, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
}

fn void corrupt_frame1_missing_color_table_rejected_cleanly() @test
{
    char[] data = $embed("data/anim_corrupt_f1_missing_ct.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 2, 0, 0, 0x12, 0x34, 0x56, 0xFF);

    test::@error(img.anim.next(), gif::MISSING_COLOR_TABLE);
}

fn void truncated_frame1_during_scan_rejected_without_leak() @test
{
    char[] data = $embed("data/anim_truncated_f1_scan.gif");
    GfxImage? res = gif::decode(mem, data);
    if (try img = res)
    {
        img.destroy();
        test::@check(false, "expected error for truncated frame 1 during scan");
    }
}

fn void malformed_and_unknown_app_extensions_handled_safely() @test
{
    char[] data = $embed("data/anim_misc_app_extensions.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 1);

    GfxAnimFrame f0 = img.anim.next()!!;
    check_px(f0.frame.as(Gray8), 1, 0, 0, 0xFF, 0x00, 0x00, 0xFF);
    GfxAnimFrame f1 = img.anim.next()!!;
    check_px(f1.frame.as(Gray8), 1, 0, 0, 0x00, 0xFF, 0x00, 0xFF);
}

fn void truncated_app_extension_rejected_without_leak() @test
{
    char[] data = $embed("data/anim_truncated_app_ext.gif");
    GfxImage? res = gif::decode(mem, data);
    if (try img = res)
    {
        img.destroy();
        test::@check(false, "expected error for truncated application extension");
    }
}

fn void lzw_deep_run_64x64_no_revbuf_underflow() @test
{
    char[] data = $embed("data/safety_lzw_deep_run_64x64.gif");
    GfxImage img = gif::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 64);
    test::eq(img.height, 64);
    test::eq(img.data.len, 64 * 64 * 4);
    for (int y = 0; y < 64; y++)
    {
        for (int x = 0; x < 64; x++)
        {
            check_px(img.data, 64, x, y, 0xFF, 0x00, 0x00, 0xFF);
        }
    }
}
