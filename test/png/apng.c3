module test::png::apng;

import std::time;
import std::gfx::image;
import std::gfx::image::png @public;

// =========================================================================
// Case A: fcTL before IDAT (IDAT is both default image and frame 0)
// =========================================================================

fn void case_a_2frames_rgba_playback_and_reset() @test
{
    char[] data = $embed("data/apng_case_a_2frames_rgba.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.PNG);
    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::@check(img.anim != null);

    // Default image (IDAT) is solid Red
    test::eq(img.data.len, 16);
    for (int i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 4 + 0], (char) 255);
        test::eq(img.data[i * 4 + 1], (char) 0);
        test::eq(img.data[i * 4 + 2], (char) 0);
        test::eq(img.data[i * 4 + 3], (char) 255);
    }

    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 3);

    // Pass 1 and Pass 2 (after reset) must yield identical frames & delays
    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        GfxAnimFrame f0 = img.anim.next()!!;
        test::eq(f0.show_for, time::ms(100));
        test::eq(f0.frame.len, 16);
        for (int i = 0; i < 4; i++)
        {
            test::eq(f0.frame.as(Rgba8)[i][0], (char) 255);
            test::eq(f0.frame.as(Rgba8)[i][1], (char) 0);
            test::eq(f0.frame.as(Rgba8)[i][2], (char) 0);
            test::eq(f0.frame.as(Rgba8)[i][3], (char) 255);
        }

        GfxAnimFrame f1 = img.anim.next()!!;
        test::eq(f1.show_for, time::ms(50));
        test::eq(f1.frame.len, 16);
        for (int i = 0; i < 4; i++)
        {
            test::eq(f1.frame.as(Rgba8)[i][0], (char) 0);
            test::eq(f1.frame.as(Rgba8)[i][1], (char) 0);
            test::eq(f1.frame.as(Rgba8)[i][2], (char) 255);
            test::eq(f1.frame.as(Rgba8)[i][3], (char) 128);
        }

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

fn void case_a_1frame_rgb_and_zero_delay_den_defaults_to_100() @test
{
    char[] data = $embed("data/apng_case_a_1frame_rgb.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 1);
    test::eq(details.loop_count, 0);

    GfxAnimFrame f0 = img.anim.next()!!;
    // delay_num=25, delay_den=0 -> 25/100s = 250ms
    test::eq(f0.show_for, time::ms(250));
    test::eq(f0.frame.len, 6);
    test::eq(f0.frame[0], (char) 0x11);
    test::eq(f0.frame[1], (char) 0x22);
    test::eq(f0.frame[2], (char) 0x33);
    test::eq(f0.frame[3], (char) 0xAA);
    test::eq(f0.frame[4], (char) 0xBB);
    test::eq(f0.frame[5], (char) 0xCC);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);

    // Reset replays the single frame
    img.anim.reset()!!;
    GfxAnimFrame replay = img.anim.next()!!;
    test::eq(replay.frame[0], (char) 0x11);
    test::eq(replay.frame[5], (char) 0xCC);
    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

// =========================================================================
// Case B: IDAT is static fallback only (first fcTL appears after IDAT)
// =========================================================================

fn void case_b_fallback_idat_excluded_from_animation() @test
{
    char[] data = $embed("data/apng_case_b_fallback_idat_2frames.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimInfo details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 1);

    // Default image (IDAT) is White
    for (sz i = 0; i < 6; i++) test::eq(img.data[i], (char) 255);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: Green, 1/4s = 250ms
        GfxAnimFrame f0 = img.anim.next()!!;
        test::eq(f0.show_for, time::ms(250));
        test::eq(f0.frame.as(Rgb8)[0][0], (char) 0);
        test::eq(f0.frame.as(Rgb8)[0][1], (char) 255);
        test::eq(f0.frame.as(Rgb8)[0][2], (char) 0);
        test::eq(f0.frame.as(Rgb8)[1][0], (char) 0);
        test::eq(f0.frame.as(Rgb8)[1][1], (char) 255);
        test::eq(f0.frame.as(Rgb8)[1][2], (char) 0);

        // Frame 1: Yellow, 0/100s = 0us
        GfxAnimFrame f1 = img.anim.next()!!;
        test::eq(f1.show_for, time::us(0));
        test::eq(f1.frame.as(Rgb8)[0][0], (char) 255);
        test::eq(f1.frame.as(Rgb8)[0][1], (char) 255);
        test::eq(f1.frame.as(Rgb8)[0][2], (char) 0);
        test::eq(f1.frame.as(Rgb8)[1][0], (char) 255);
        test::eq(f1.frame.as(Rgb8)[1][1], (char) 255);
        test::eq(f1.frame.as(Rgb8)[1][2], (char) 0);

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

// =========================================================================
// Sub-rect placement, multi-fdAT reassembly, ancillary skipping
// =========================================================================

fn void subrect_offset_overwrites_only_target_region() @test
{
    char[] data = $embed("data/apng_subrect_offset_3x3_rgba.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.len, 3 * 3 * 4);

    // Frame 1: 1x2 at (1, 1) -> updates (1,1)=Red and (1,2)=Green; other 7 stay (0x10,0x20,0x30,0xFF)
    GfxAnimFrame f1 = img.anim.next()!!;
    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            char[<4>] px = f1.frame.as(Rgba8)[y * 3 + x];
            if (x == 1 && y == 1) {
                test::eq(px[0], (char) 0xFF); test::eq(px[1], (char) 0x00);
                test::eq(px[2], (char) 0x00); test::eq(px[3], (char) 0xFF);
            } else if (x == 1 && y == 2) {
                test::eq(px[0], (char) 0x00); test::eq(px[1], (char) 0xFF);
                test::eq(px[2], (char) 0x00); test::eq(px[3], (char) 0xFF);
            } else {
                test::eq(px[0], (char) 0x10); test::eq(px[1], (char) 0x20);
                test::eq(px[2], (char) 0x30); test::eq(px[3], (char) 0xFF);
            }
        }
    }
}

fn void multi_fdat_split_and_interleaved_ancillary_chunks() @test
{
    char[] data = $embed("data/apng_multi_fdat_split.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.show_for, time::ms(50));
    test::eq(f0.frame.as(Rgba8)[0][0], (char) 255);
    test::eq(f0.frame.as(Rgba8)[0][2], (char) 0);

    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.show_for, time::ms(100));
    for (int i = 0; i < 4; i++)
    {
        test::eq(f1.frame.as(Rgba8)[i][0], (char) 0);
        test::eq(f1.frame.as(Rgba8)[i][1], (char) 0);
        test::eq(f1.frame.as(Rgba8)[i][2], (char) 255);
        test::eq(f1.frame.as(Rgba8)[i][3], (char) 128);
    }

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

// =========================================================================
// Color formats across multiple frames: Indexed+tRNS, Adam7, 16-bit
// =========================================================================

fn void indexed_plte_trns_consistent_across_frames() @test
{
    char[] data = $embed("data/apng_indexed_trns_2frames.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGBA);
    test::@check(img.anim != null);

    // Frame 0: idx [0, 1] -> (255,0,0,0x40), (0,255,0,0x80)
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.as(Rgba8)[0][0], (char) 255); test::eq(f0.frame.as(Rgba8)[0][3], (char) 0x40);
    test::eq(f0.frame.as(Rgba8)[1][1], (char) 255); test::eq(f0.frame.as(Rgba8)[1][3], (char) 0x80);

    // Frame 1: idx [2, 0] -> (0,0,255,0xFF), (255,0,0,0x40)
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 255); test::eq(f1.frame.as(Rgba8)[0][3], (char) 0xFF);
    test::eq(f1.frame.as(Rgba8)[1][0], (char) 255); test::eq(f1.frame.as(Rgba8)[1][3], (char) 0x40);
}

fn void interlaced_adam7_subrect_frame() @test
{
    char[] data = $embed("data/apng_interlaced_adam7_2frames.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    GfxAnimFrame f0 = img.anim.next()!!;
    for (int y = 0; y < 4; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            char[<3>] px = f0.frame.as(Rgb8)[y * 4 + x];
            test::eq(px[0], (char) ((x * 40) & 0xFF));
            test::eq(px[1], (char) ((y * 40) & 0xFF));
            test::eq(px[2], (char) 0xAA);
        }
    }

    // Frame 1: 3x3 interlaced sub-rect at (1, 1)
    GfxAnimFrame f1 = img.anim.next()!!;
    for (int y = 0; y < 4; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            char[<3>] px = f1.frame.as(Rgb8)[y * 4 + x];
            if (x >= 1 && y >= 1) {
                test::eq(px[0], (char) ((x * 50) & 0xFF));
                test::eq(px[1], (char) ((y * 50) & 0xFF));
                test::eq(px[2], (char) 0x55);
            } else {
                test::eq(px[0], (char) ((x * 40) & 0xFF));
                test::eq(px[1], (char) ((y * 40) & 0xFF));
                test::eq(px[2], (char) 0xAA);
            }
        }
    }
}

fn void bit16_rgb_2frames() @test
{
    char[] data = $embed("data/apng_16bit_rgb_2frames.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.depth, image::GfxDepth.U16);
    test::@check(img.anim != null);

    GfxAnimFrame f0 = img.anim.next()!!;
    ushort *p0 = (ushort*) f0.frame.ptr;
    test::eq(p0[0], (ushort) 0x0102);
    test::eq(p0[1], (ushort) 0x0304);
    test::eq(p0[2], (ushort) 0x0506);
    test::eq(p0[3], (ushort) 0x1112);
    test::eq(p0[4], (ushort) 0x1314);
    test::eq(p0[5], (ushort) 0x1516);

    GfxAnimFrame f1 = img.anim.next()!!;
    ushort *p1 = (ushort*) f1.frame.ptr;
    test::eq(p1[0], (ushort) 0xF1F2);
    test::eq(p1[1], (ushort) 0xF3F4);
    test::eq(p1[2], (ushort) 0xF5F6);
    test::eq(p1[3], (ushort) 0xA1A2);
    test::eq(p1[4], (ushort) 0xA3A4);
    test::eq(p1[5], (ushort) 0xA5A6);
}

// =========================================================================
// File-backed playback (png::read owns & closes heap File*)
// =========================================================================

fn void read_from_disk_streams_and_closes_cleanly() @test
{
    GfxImage img = png::read(mem, "test/png/data/apng_case_a_2frames_rgba.png")!!;
    defer img.destroy();

    test::@check(img.anim != null);
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.as(Rgba8)[0][0], (char) 255);
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 255);
    test::@error(img.anim.next(), image::NO_MORE_FRAMES);

    img.anim.reset()!!;
    GfxAnimFrame r0 = img.anim.next()!!;
    test::eq(r0.frame.as(Rgba8)[0][0], (char) 255);
}

// =========================================================================
// Error paths during streaming playback (no leaks or underflows)
// =========================================================================

fn void bad_fdat_sequence_returns_invalid_frame_sequence() @test
{
    char[] data = $embed("data/apng_bad_fdat_seq.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::INVALID_FRAME_SEQUENCE);
}

fn void fdat_length_under_4_returns_corrupt_png() @test
{
    char[] data = $embed("data/apng_fdat_len_under_4.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void bad_fdat_crc_returns_checksum_failed() @test
{
    char[] data = $embed("data/apng_bad_fdat_crc.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    (void) img.anim.next()!!;
    test::@error(img.anim.next(), image::CHECKSUM_FAILED);
}

// =========================================================================
// Dispose ops: BACKGROUND, PREVIOUS, consecutive PREVIOUS, frame-0 PREVIOUS
// =========================================================================

fn void dispose_background_clears_previous_rect_to_zero() @test
{
    char[] data = $embed("data/apng_dispose_background_3frames.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: 3x3 solid Red
        GfxAnimFrame f0 = img.anim.next()!!;
        for (int i = 0; i < 9; i++)
        {
            test::eq(f0.frame.as(Rgba8)[i][0], (char) 255);
            test::eq(f0.frame.as(Rgba8)[i][1], (char) 0);
            test::eq(f0.frame.as(Rgba8)[i][2], (char) 0);
            test::eq(f0.frame.as(Rgba8)[i][3], (char) 255);
        }

        // Frame 1 (DISPOSE_BACKGROUND): 1x2 Green at (1,0)..(1,1)
        GfxAnimFrame f1 = img.anim.next()!!;
        test::eq(f1.frame.as(Rgba8)[1][1], (char) 255);
        test::eq(f1.frame.as(Rgba8)[4][1], (char) 255);
        test::eq(f1.frame.as(Rgba8)[0][0], (char) 255);

        // Frame 2: (1,0) and (1,1) cleared to transparent black; (2,2)=Blue; rest=Red
        GfxAnimFrame f2 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                char[<4>] px = f2.frame.as(Rgba8)[y * 3 + x];
                if (x == 1 && (y == 0 || y == 1)) {
                    test::eq(px[0], (char) 0); test::eq(px[1], (char) 0);
                    test::eq(px[2], (char) 0); test::eq(px[3], (char) 0);
                } else if (x == 2 && y == 2) {
                    test::eq(px[0], (char) 0); test::eq(px[1], (char) 0);
                    test::eq(px[2], (char) 255); test::eq(px[3], (char) 255);
                } else {
                    test::eq(px[0], (char) 255); test::eq(px[1], (char) 0);
                    test::eq(px[2], (char) 0); test::eq(px[3], (char) 255);
                }
            }
        }

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

fn void dispose_previous_restores_canvas_before_frame() @test
{
    char[] data = $embed("data/apng_dispose_previous_3frames.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: 3x3 solid Red
        (void) img.anim.next()!!;

        // Frame 1 (DISPOSE_PREVIOUS): 2x2 Green at (0,0)
        GfxAnimFrame f1 = img.anim.next()!!;
        test::eq(f1.frame.as(Rgba8)[0][1], (char) 255);
        test::eq(f1.frame.as(Rgba8)[4][1], (char) 255);
        test::eq(f1.frame.as(Rgba8)[8][0], (char) 255);

        // Frame 2: (0,0)..(1,1) restored to Red, (2,2)=Blue
        GfxAnimFrame f2 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                char[<4>] px = f2.frame.as(Rgba8)[y * 3 + x];
                if (x == 2 && y == 2) {
                    test::eq(px[0], (char) 0); test::eq(px[1], (char) 0);
                    test::eq(px[2], (char) 255); test::eq(px[3], (char) 255);
                } else {
                    test::eq(px[0], (char) 255); test::eq(px[1], (char) 0);
                    test::eq(px[2], (char) 0); test::eq(px[3], (char) 255);
                }
            }
        }

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

fn void dispose_previous_consecutive_frames() @test
{
    char[] data = $embed("data/apng_dispose_previous_consecutive.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    // Frame 0: [Red, Red, Red]
    (void) img.anim.next()!!;

    // Frame 1 (PREVIOUS): [Green, Red, Red]
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][1], (char) 255);
    test::eq(f1.frame.as(Rgba8)[1][0], (char) 255);
    test::eq(f1.frame.as(Rgba8)[2][0], (char) 255);

    // Frame 2 (PREVIOUS): [Red, Blue, Red]
    GfxAnimFrame f2 = img.anim.next()!!;
    test::eq(f2.frame.as(Rgba8)[0][0], (char) 255); test::eq(f2.frame.as(Rgba8)[0][1], (char) 0);
    test::eq(f2.frame.as(Rgba8)[1][2], (char) 255); test::eq(f2.frame.as(Rgba8)[1][0], (char) 0);
    test::eq(f2.frame.as(Rgba8)[2][0], (char) 255);

    // Frame 3 (NONE): [Red, Red, Yellow]
    GfxAnimFrame f3 = img.anim.next()!!;
    test::eq(f3.frame.as(Rgba8)[0][0], (char) 255); test::eq(f3.frame.as(Rgba8)[0][1], (char) 0);
    test::eq(f3.frame.as(Rgba8)[1][0], (char) 255); test::eq(f3.frame.as(Rgba8)[1][2], (char) 0);
    test::eq(f3.frame.as(Rgba8)[2][0], (char) 255); test::eq(f3.frame.as(Rgba8)[2][1], (char) 255);
    test::eq(f3.frame.as(Rgba8)[2][2], (char) 0);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

fn void dispose_previous_on_frame0_acts_as_background() @test
{
    char[] data = $embed("data/apng_dispose_frame0_previous_as_background.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    // Frame 0 (PREVIOUS): [Red, Red]
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.as(Rgba8)[0][0], (char) 255);
    test::eq(f0.frame.as(Rgba8)[1][0], (char) 255);

    // Frame 1: Frame 0 cleared to transparent black, then (1,0)=Green -> [(0,0,0,0), Green]
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][0], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][1], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][3], (char) 0);

    test::eq(f1.frame.as(Rgba8)[1][0], (char) 0);
    test::eq(f1.frame.as(Rgba8)[1][1], (char) 255);
    test::eq(f1.frame.as(Rgba8)[1][2], (char) 0);
    test::eq(f1.frame.as(Rgba8)[1][3], (char) 255);
}

fn void bad_dispose_op_rejected() @test
{
    char[] data = $embed("data/apng_bad_dispose_op_3.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

// =========================================================================
// Blend ops: OVER (RGBA8, GRAY_ALPHA8, RGBA16, RGB8) vs SOURCE
// =========================================================================

fn void blend_over_rgba8_all_cases() @test
{
    char[] data = $embed("data/apng_blend_over_rgba8.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    // Frame 0 (SOURCE)
    (void) img.anim.next()!!;

    // Frame 1 (OVER)
    GfxAnimFrame f1 = img.anim.next()!!;
    // px0: (255,0,0,128) over (0,0,255,255) -> (128, 0, 127, 255)
    test::eq(f1.frame.as(Rgba8)[0][0], (char) 128);
    test::eq(f1.frame.as(Rgba8)[0][1], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 127);
    test::eq(f1.frame.as(Rgba8)[0][3], (char) 255);
    // px1: (200,0,0,128) over (0,100,0,128) -> (134, 33, 0, 192)
    test::eq(f1.frame.as(Rgba8)[1][0], (char) 134);
    test::eq(f1.frame.as(Rgba8)[1][1], (char) 33);
    test::eq(f1.frame.as(Rgba8)[1][2], (char) 0);
    test::eq(f1.frame.as(Rgba8)[1][3], (char) 192);
    // px2: (10,20,30,128) over (0,0,0,0) -> (10, 20, 30, 128)
    test::eq(f1.frame.as(Rgba8)[2][0], (char) 10);
    test::eq(f1.frame.as(Rgba8)[2][1], (char) 20);
    test::eq(f1.frame.as(Rgba8)[2][2], (char) 30);
    test::eq(f1.frame.as(Rgba8)[2][3], (char) 128);
    // px3: (99,88,77,0) over (50,60,70,255) -> (50, 60, 70, 255)
    test::eq(f1.frame.as(Rgba8)[3][0], (char) 50);
    test::eq(f1.frame.as(Rgba8)[3][1], (char) 60);
    test::eq(f1.frame.as(Rgba8)[3][2], (char) 70);
    test::eq(f1.frame.as(Rgba8)[3][3], (char) 255);

    // Frame 2 (OVER): opaque (11,22,33,255) at x=1 replaces semi-transparent px1
    GfxAnimFrame f2 = img.anim.next()!!;
    test::eq(f2.frame.as(Rgba8)[1][0], (char) 11);
    test::eq(f2.frame.as(Rgba8)[1][1], (char) 22);
    test::eq(f2.frame.as(Rgba8)[1][2], (char) 33);
    test::eq(f2.frame.as(Rgba8)[1][3], (char) 255);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

fn void blend_over_gray_alpha8() @test
{
    char[] data = $embed("data/apng_blend_over_gray_alpha8.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.GRAY_ALPHA);
    (void) img.anim.next()!!;

    GfxAnimFrame f1 = img.anim.next()!!;
    // px0: (255,128) over (0,255) -> (128, 255)
    test::eq(f1.frame.as(GrayAlpha8)[0][0], (char) 128);
    test::eq(f1.frame.as(GrayAlpha8)[0][1], (char) 255);
    // px1: (200,128) over (100,128) -> (167, 192)
    test::eq(f1.frame.as(GrayAlpha8)[1][0], (char) 167);
    test::eq(f1.frame.as(GrayAlpha8)[1][1], (char) 192);
}

fn void blend_over_rgba16() @test
{
    char[] data = $embed("data/apng_blend_over_rgba16.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGBA);
    test::eq(img.depth, image::GfxDepth.U16);
    (void) img.anim.next()!!;

    GfxAnimFrame f1 = img.anim.next()!!;
    // px0: (65535,0,0,32768) over (0,0,65535,65535) -> (32768, 0, 32767, 65535)
    test::eq(f1.frame.as(Rgba16)[0][0], (ushort) 32768);
    test::eq(f1.frame.as(Rgba16)[0][1], (ushort) 0);
    test::eq(f1.frame.as(Rgba16)[0][2], (ushort) 32767);
    test::eq(f1.frame.as(Rgba16)[0][3], (ushort) 65535);
    // px1: da==0 -> copied verbatim
    test::eq(f1.frame.as(Rgba16)[1][0], (ushort) 0x1234);
    test::eq(f1.frame.as(Rgba16)[1][1], (ushort) 0x5678);
    test::eq(f1.frame.as(Rgba16)[1][2], (ushort) 0x9ABC);
    test::eq(f1.frame.as(Rgba16)[1][3], (ushort) 0x8000);
}

fn void blend_over_opaque_rgb8_overwrites() @test
{
    char[] data = $embed("data/apng_blend_over_opaque_rgb8.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgb8)[0][0], (char) 0);
    test::eq(f1.frame.as(Rgb8)[0][1], (char) 0);
    test::eq(f1.frame.as(Rgb8)[0][2], (char) 255);
}

fn void blend_source_with_zero_alpha_replaces_dst() @test
{
    char[] data = $embed("data/apng_blend_source_replaces_alpha.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][0], (char) 10);
    test::eq(f1.frame.as(Rgba8)[0][1], (char) 20);
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 30);
    test::eq(f1.frame.as(Rgba8)[0][3], (char) 0);
}

// =========================================================================
// Strict APNG validation (bounds, ordering, frame counts, misplaced chunks)
// =========================================================================

fn void bad_blend_op_rejected() @test
{
    char[] data = $embed("data/apng_err_bad_blend_op_2.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void fctl_zero_width_rejected() @test
{
    char[] data = $embed("data/apng_err_fctl_zero_w.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    // Error occurs when frame 0 looks ahead to frame 1's fcTL
    test::@error(img.anim.next(), image::INVALID_DIMENSIONS);
}

fn void fctl_out_of_bounds_rect_rejected() @test
{
    char[] data = $embed("data/apng_err_fctl_oob_rect.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void fctl_overflow_rect_rejected() @test
{
    char[] data = $embed("data/apng_err_fctl_overflow_rect.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void fctl_before_idat_subrect_rejected() @test
{
    char[] data = $embed("data/apng_err_fctl_before_idat_subrect.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void actl_zero_frames_rejected() @test
{
    char[] data = $embed("data/apng_err_actl_zero_frames.png");
    GfxImage? res = png::decode(mem, data);
    if (try img = res)
    {
        img.destroy();
        test::@check(false, "expected CORRUPT_PNG for acTL with num_frames=0, but decode succeeded");
        return;
    }
    test::@error(res, png::CORRUPT_PNG);
}

fn void actl_after_idat_rejected() @test
{
    char[] data = $embed("data/apng_err_actl_after_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void fctl_without_actl_rejected() @test
{
    char[] data = $embed("data/apng_err_fctl_without_actl.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void fdat_before_idat_rejected() @test
{
    char[] data = $embed("data/apng_err_fdat_before_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void nonconsecutive_fdat_rejected() @test
{
    char[] data = $embed("data/apng_err_nonconsecutive_fdat.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void empty_frame_without_fdat_rejected() @test
{
    char[] data = $embed("data/apng_err_empty_frame.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), image::INVALID_FRAME);
}

fn void too_few_frames_before_iend_rejected() @test
{
    char[] data = $embed("data/apng_err_too_few_frames_iend.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void too_many_frames_extra_fctl_rejected() @test
{
    char[] data = $embed("data/apng_err_too_many_frames_fctl.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void duplicate_actl_during_playback_rejected() @test
{
    char[] data = $embed("data/apng_err_duplicate_actl_in_next.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

// =========================================================================
// Extra edge cases & combined interactions
// =========================================================================

fn void case_b_frame0_subrect_leaves_rest_of_canvas_transparent() @test
{
    char[] data = $embed("data/apng_case_b_frame0_subrect.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    // Fallback IDAT is solid White
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[3], (char) 255);

    // Frame 0 is 1x1 Red at (1,1); rest of 3x3 canvas MUST be transparent black (0,0,0,0), not White
    GfxAnimFrame f0 = img.anim.next()!!;
    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            char[<4>] px = f0.frame.as(Rgba8)[y * 3 + x];
            if (x == 1 && y == 1) {
                test::eq(px[0], (char) 255); test::eq(px[1], (char) 0);
                test::eq(px[2], (char) 0);   test::eq(px[3], (char) 255);
            } else {
                test::eq(px[0], (char) 0); test::eq(px[1], (char) 0);
                test::eq(px[2], (char) 0); test::eq(px[3], (char) 0);
            }
        }
    }
    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

fn void dispose_previous_combined_with_blend_over() @test
{
    char[] data = $embed("data/apng_dispose_previous_with_blend_over.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    // Frame 0: opaque Blue (0, 0, 255, 255)
    (void) img.anim.next()!!;

    // Frame 1 (PREVIOUS + OVER): semi Red over Blue -> (128, 0, 127, 255)
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][0], (char) 128);
    test::eq(f1.frame.as(Rgba8)[0][1], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 127);
    test::eq(f1.frame.as(Rgba8)[0][3], (char) 255);

    // Frame 2 (NONE + OVER): restores Blue first, then blends semi Green over Blue -> (0, 128, 127, 255)
    GfxAnimFrame f2 = img.anim.next()!!;
    test::eq(f2.frame.as(Rgba8)[0][0], (char) 0);
    test::eq(f2.frame.as(Rgba8)[0][1], (char) 128);
    test::eq(f2.frame.as(Rgba8)[0][2], (char) 127);
    test::eq(f2.frame.as(Rgba8)[0][3], (char) 255);
}

fn void rgb8_trns_keyed_alpha_with_blend_over() @test
{
    char[] data = $embed("data/apng_rgb8_trns_blend_over.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGBA);
    (void) img.anim.next()!!;

    // Frame 1 (OVER): px0=Green(key -> a=0 -> keeps Blue), px1=Red(a=255 -> overwrites with Red)
    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][0], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][1], (char) 0);
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 255);
    test::eq(f1.frame.as(Rgba8)[0][3], (char) 255);

    test::eq(f1.frame.as(Rgba8)[1][0], (char) 255);
    test::eq(f1.frame.as(Rgba8)[1][1], (char) 0);
    test::eq(f1.frame.as(Rgba8)[1][2], (char) 0);
    test::eq(f1.frame.as(Rgba8)[1][3], (char) 255);
}

fn void fctl_before_plte_and_trns_accepted() @test
{
    char[] data = $embed("data/apng_fctl_before_plte_trns.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGBA);
    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.as(Rgba8)[0][0], (char) 255); test::eq(f0.frame.as(Rgba8)[0][3], (char) 0x40);
    test::eq(f0.frame.as(Rgba8)[1][1], (char) 255); test::eq(f0.frame.as(Rgba8)[1][3], (char) 0x80);

    GfxAnimFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.as(Rgba8)[0][2], (char) 255); test::eq(f1.frame.as(Rgba8)[0][3], (char) 0xFF);
    test::eq(f1.frame.as(Rgba8)[1][0], (char) 255); test::eq(f1.frame.as(Rgba8)[1][3], (char) 0x40);
}

fn void gray4_odd_width_subrect_frame() @test
{
    char[] data = $embed("data/apng_gray4_odd_subrect.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.GRAY);
    (void) img.anim.next()!!;

    // Frame 1 overwrites x=1..3 with [0xFF, 0xEE, 0xDD]; x=0 stays 0x00, x=4 stays 0x44
    GfxAnimFrame f1 = img.anim.next()!!;
    char[5] expected_row = { 0x00, 0xFF, 0xEE, 0xDD, 0x44 };
    for (int y = 0; y < 2; y++)
    {
        for (int x = 0; x < 5; x++)
        {
            test::eq(f1.frame.as(Gray8)[y * 5 + x], expected_row[x]);
        }
    }
}

fn void blend_over_gray_alpha16() @test
{
    char[] data = $embed("data/apng_blend_over_gray_alpha16.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.GRAY_ALPHA);
    test::eq(img.depth, image::GfxDepth.U16);
    (void) img.anim.next()!!;

    GfxAnimFrame f1 = img.anim.next()!!;
    ushort *px = (ushort*) f1.frame.ptr;
    // px0: (65535, 32768) over (0, 65535) -> (32768, 65535)
    test::eq(px[0], (ushort) 32768);
    test::eq(px[1], (ushort) 65535);
    // px1: da==0 -> (0x4321, 0x8000)
    test::eq(px[2], (ushort) 0x4321);
    test::eq(px[3], (ushort) 0x8000);
}

fn void destroy_without_calling_next_and_double_destroy_safe() @test
{
    char[] data = $embed("data/apng_case_a_2frames_rgba.png");
    GfxImage img = png::decode(mem, data)!!;
    img.destroy();
    img.destroy();

    GfxImage disk_img = png::read(mem, "test/png/data/apng_case_a_2frames_rgba.png")!!;
    disk_img.destroy();
    disk_img.destroy();
}

fn void reset_recovers_after_mid_stream_error() @test
{
    char[] data = $embed("data/apng_bad_fdat_crc.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    GfxAnimFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.as(Rgba8)[0][0], (char) 255);
    test::@error(img.anim.next(), image::CHECKSUM_FAILED);
    // Calling next() again without reset must fail cleanly
    test::@error(img.anim.next(), image::INVALID_FRAME);

    // Calling reset() recovers and replays frame 0 cleanly
    img.anim.reset()!!;
    GfxAnimFrame replay = img.anim.next()!!;
    test::eq(replay.frame.as(Rgba8)[0][0], (char) 255);
}

fn void duplicate_actl_before_idat_rejected() @test
{
    char[] data = $embed("data/apng_err_duplicate_actl_before_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void duplicate_fctl_before_idat_rejected() @test
{
    char[] data = $embed("data/apng_err_duplicate_fctl_before_idat.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void actl_without_any_fctl_before_iend_rejected() @test
{
    char[] data = $embed("data/apng_err_actl_no_fctl_before_iend.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}

fn void fdat_in_idat_frame0_rejected() @test
{
    char[] data = $embed("data/apng_err_fdat_in_idat_frame0.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void idat_in_fdat_frame1_rejected() @test
{
    char[] data = $embed("data/apng_err_idat_in_fdat_frame1.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void stray_trns_during_playback_rejected() @test
{
    char[] data = $embed("data/apng_err_trns_in_next.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void nonzero_iend_length_during_playback_rejected() @test
{
    char[] data = $embed("data/apng_err_nonzero_iend_in_next.png");
    GfxImage img = png::decode(mem, data)!!;
    defer img.destroy();

    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}
