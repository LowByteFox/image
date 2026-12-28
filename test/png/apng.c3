module test::png::apng;

import std::time;
import std::gfx::image;
import std::gfx::image::png;

// =========================================================================
// Case A: fcTL before IDAT (IDAT is both default image and frame 0)
// =========================================================================

fn void case_a_2frames_rgba_playback_and_reset() @test
{
    char[] data = $embed("data/apng_case_a_2frames_rgba.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::Type.PNG);
    test::eq(img.channel, image::Channel.RGBA);
    test::eq(img.depth, image::Depth.U8);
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

    AnimationDetails details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 3);

    // Pass 1 and Pass 2 (after reset) must yield identical frames & delays
    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        NextFrame f0 = img.anim.next()!!;
        test::eq(f0.show_for, time::ms(100));
        test::eq(f0.frame.raw.len, 16);
        for (int i = 0; i < 4; i++)
        {
            test::eq(f0.frame.rgba8[i][0], (char) 255);
            test::eq(f0.frame.rgba8[i][1], (char) 0);
            test::eq(f0.frame.rgba8[i][2], (char) 0);
            test::eq(f0.frame.rgba8[i][3], (char) 255);
        }

        NextFrame f1 = img.anim.next()!!;
        test::eq(f1.show_for, time::ms(50));
        test::eq(f1.frame.raw.len, 16);
        for (int i = 0; i < 4; i++)
        {
            test::eq(f1.frame.rgba8[i][0], (char) 0);
            test::eq(f1.frame.rgba8[i][1], (char) 0);
            test::eq(f1.frame.rgba8[i][2], (char) 255);
            test::eq(f1.frame.rgba8[i][3], (char) 128);
        }

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

fn void case_a_1frame_rgb_and_zero_delay_den_defaults_to_100() @test
{
    char[] data = $embed("data/apng_case_a_1frame_rgb.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    AnimationDetails details = img.anim.details();
    test::eq(details.frame_count, 1);
    test::eq(details.loop_count, 0);

    NextFrame f0 = img.anim.next()!!;
    // delay_num=25, delay_den=0 -> 25/100s = 250ms
    test::eq(f0.show_for, time::ms(250));
    test::eq(f0.frame.raw.len, 6);
    test::eq(f0.frame.raw[0], (char) 0x11);
    test::eq(f0.frame.raw[1], (char) 0x22);
    test::eq(f0.frame.raw[2], (char) 0x33);
    test::eq(f0.frame.raw[3], (char) 0xAA);
    test::eq(f0.frame.raw[4], (char) 0xBB);
    test::eq(f0.frame.raw[5], (char) 0xCC);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);

    // Reset replays the single frame
    img.anim.reset()!!;
    NextFrame replay = img.anim.next()!!;
    test::eq(replay.frame.raw[0], (char) 0x11);
    test::eq(replay.frame.raw[5], (char) 0xCC);
    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

// =========================================================================
// Case B: IDAT is static fallback only (first fcTL appears after IDAT)
// =========================================================================

fn void case_b_fallback_idat_excluded_from_animation() @test
{
    char[] data = $embed("data/apng_case_b_fallback_idat_2frames.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    AnimationDetails details = img.anim.details();
    test::eq(details.frame_count, 2);
    test::eq(details.loop_count, 1);

    // Default image (IDAT) is White
    for (sz i = 0; i < 6; i++) test::eq(img.data[i], (char) 255);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: Green, 1/4s = 250ms
        NextFrame f0 = img.anim.next()!!;
        test::eq(f0.show_for, time::ms(250));
        test::eq(f0.frame.rgb8[0][0], (char) 0);
        test::eq(f0.frame.rgb8[0][1], (char) 255);
        test::eq(f0.frame.rgb8[0][2], (char) 0);
        test::eq(f0.frame.rgb8[1][0], (char) 0);
        test::eq(f0.frame.rgb8[1][1], (char) 255);
        test::eq(f0.frame.rgb8[1][2], (char) 0);

        // Frame 1: Yellow, 0/100s = 0us
        NextFrame f1 = img.anim.next()!!;
        test::eq(f1.show_for, time::us(0));
        test::eq(f1.frame.rgb8[0][0], (char) 255);
        test::eq(f1.frame.rgb8[0][1], (char) 255);
        test::eq(f1.frame.rgb8[0][2], (char) 0);
        test::eq(f1.frame.rgb8[1][0], (char) 255);
        test::eq(f1.frame.rgb8[1][1], (char) 255);
        test::eq(f1.frame.rgb8[1][2], (char) 0);

        test::@error(img.anim.next(), image::NO_MORE_FRAMES);
    }
}

// =========================================================================
// Sub-rect placement, multi-fdAT reassembly, ancillary skipping
// =========================================================================

fn void subrect_offset_overwrites_only_target_region() @test
{
    char[] data = $embed("data/apng_subrect_offset_3x3_rgba.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.raw.len, 3 * 3 * 4);

    // Frame 1: 1x2 at (1, 1) -> updates (1,1)=Red and (1,2)=Green; other 7 stay (0x10,0x20,0x30,0xFF)
    NextFrame f1 = img.anim.next()!!;
    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 3; x++)
        {
            char[<4>] px = f1.frame.rgba8[y * 3 + x];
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
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.show_for, time::ms(50));
    test::eq(f0.frame.rgba8[0][0], (char) 255);
    test::eq(f0.frame.rgba8[0][2], (char) 0);

    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.show_for, time::ms(100));
    for (int i = 0; i < 4; i++)
    {
        test::eq(f1.frame.rgba8[i][0], (char) 0);
        test::eq(f1.frame.rgba8[i][1], (char) 0);
        test::eq(f1.frame.rgba8[i][2], (char) 255);
        test::eq(f1.frame.rgba8[i][3], (char) 128);
    }

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

// =========================================================================
// Color formats across multiple frames: Indexed+tRNS, Adam7, 16-bit
// =========================================================================

fn void indexed_plte_trns_consistent_across_frames() @test
{
    char[] data = $embed("data/apng_indexed_trns_2frames.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::Channel.RGBA);
    test::@check(img.anim != null);

    // Frame 0: idx [0, 1] -> (255,0,0,0x40), (0,255,0,0x80)
    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.rgba8[0][0], (char) 255); test::eq(f0.frame.rgba8[0][3], (char) 0x40);
    test::eq(f0.frame.rgba8[1][1], (char) 255); test::eq(f0.frame.rgba8[1][3], (char) 0x80);

    // Frame 1: idx [2, 0] -> (0,0,255,0xFF), (255,0,0,0x40)
    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.rgba8[0][2], (char) 255); test::eq(f1.frame.rgba8[0][3], (char) 0xFF);
    test::eq(f1.frame.rgba8[1][0], (char) 255); test::eq(f1.frame.rgba8[1][3], (char) 0x40);
}

fn void interlaced_adam7_subrect_frame() @test
{
    char[] data = $embed("data/apng_interlaced_adam7_2frames.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    NextFrame f0 = img.anim.next()!!;
    for (int y = 0; y < 4; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            char[<3>] px = f0.frame.rgb8[y * 4 + x];
            test::eq(px[0], (char) ((x * 40) & 0xFF));
            test::eq(px[1], (char) ((y * 40) & 0xFF));
            test::eq(px[2], (char) 0xAA);
        }
    }

    // Frame 1: 3x3 interlaced sub-rect at (1, 1)
    NextFrame f1 = img.anim.next()!!;
    for (int y = 0; y < 4; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            char[<3>] px = f1.frame.rgb8[y * 4 + x];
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
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::Channel.RGB);
    test::eq(img.depth, image::Depth.U16);
    test::@check(img.anim != null);

    NextFrame f0 = img.anim.next()!!;
    ushort *p0 = (ushort*) f0.frame.raw.ptr;
    test::eq(p0[0], (ushort) 0x0102);
    test::eq(p0[1], (ushort) 0x0304);
    test::eq(p0[2], (ushort) 0x0506);
    test::eq(p0[3], (ushort) 0x1112);
    test::eq(p0[4], (ushort) 0x1314);
    test::eq(p0[5], (ushort) 0x1516);

    NextFrame f1 = img.anim.next()!!;
    ushort *p1 = (ushort*) f1.frame.raw.ptr;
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
    Image img = png::read(mem, "test/png/data/apng_case_a_2frames_rgba.png")!!;
    defer img.destroy();

    test::@check(img.anim != null);
    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.rgba8[0][0], (char) 255);
    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.rgba8[0][2], (char) 255);
    test::@error(img.anim.next(), image::NO_MORE_FRAMES);

    img.anim.reset()!!;
    NextFrame r0 = img.anim.next()!!;
    test::eq(r0.frame.rgba8[0][0], (char) 255);
}

// =========================================================================
// Error paths during streaming playback (no leaks or underflows)
// =========================================================================

fn void bad_fdat_sequence_returns_invalid_frame_sequence() @test
{
    char[] data = $embed("data/apng_bad_fdat_seq.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::INVALID_FRAME_SEQUENCE);
}

fn void fdat_length_under_4_returns_corrupt_png() @test
{
    char[] data = $embed("data/apng_fdat_len_under_4.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);
    (void) img.anim.next()!!;
    test::@error(img.anim.next(), png::CORRUPT_PNG);
}

fn void bad_fdat_crc_returns_checksum_failed() @test
{
    char[] data = $embed("data/apng_bad_fdat_crc.png");
    Image img = png::decode(mem, data)!!;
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
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: 3x3 solid Red
        NextFrame f0 = img.anim.next()!!;
        for (int i = 0; i < 9; i++)
        {
            test::eq(f0.frame.rgba8[i][0], (char) 255);
            test::eq(f0.frame.rgba8[i][1], (char) 0);
            test::eq(f0.frame.rgba8[i][2], (char) 0);
            test::eq(f0.frame.rgba8[i][3], (char) 255);
        }

        // Frame 1 (DISPOSE_BACKGROUND): 1x2 Green at (1,0)..(1,1)
        NextFrame f1 = img.anim.next()!!;
        test::eq(f1.frame.rgba8[1][1], (char) 255);
        test::eq(f1.frame.rgba8[4][1], (char) 255);
        test::eq(f1.frame.rgba8[0][0], (char) 255);

        // Frame 2: (1,0) and (1,1) cleared to transparent black; (2,2)=Blue; rest=Red
        NextFrame f2 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                char[<4>] px = f2.frame.rgba8[y * 3 + x];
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
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    for (int pass = 0; pass < 2; pass++)
    {
        if (pass > 0) img.anim.reset()!!;

        // Frame 0: 3x3 solid Red
        (void) img.anim.next()!!;

        // Frame 1 (DISPOSE_PREVIOUS): 2x2 Green at (0,0)
        NextFrame f1 = img.anim.next()!!;
        test::eq(f1.frame.rgba8[0][1], (char) 255);
        test::eq(f1.frame.rgba8[4][1], (char) 255);
        test::eq(f1.frame.rgba8[8][0], (char) 255);

        // Frame 2: (0,0)..(1,1) restored to Red, (2,2)=Blue
        NextFrame f2 = img.anim.next()!!;
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 3; x++)
            {
                char[<4>] px = f2.frame.rgba8[y * 3 + x];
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
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    // Frame 0: [Red, Red, Red]
    (void) img.anim.next()!!;

    // Frame 1 (PREVIOUS): [Green, Red, Red]
    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.rgba8[0][1], (char) 255);
    test::eq(f1.frame.rgba8[1][0], (char) 255);
    test::eq(f1.frame.rgba8[2][0], (char) 255);

    // Frame 2 (PREVIOUS): [Red, Blue, Red]
    NextFrame f2 = img.anim.next()!!;
    test::eq(f2.frame.rgba8[0][0], (char) 255); test::eq(f2.frame.rgba8[0][1], (char) 0);
    test::eq(f2.frame.rgba8[1][2], (char) 255); test::eq(f2.frame.rgba8[1][0], (char) 0);
    test::eq(f2.frame.rgba8[2][0], (char) 255);

    // Frame 3 (NONE): [Red, Red, Yellow]
    NextFrame f3 = img.anim.next()!!;
    test::eq(f3.frame.rgba8[0][0], (char) 255); test::eq(f3.frame.rgba8[0][1], (char) 0);
    test::eq(f3.frame.rgba8[1][0], (char) 255); test::eq(f3.frame.rgba8[1][2], (char) 0);
    test::eq(f3.frame.rgba8[2][0], (char) 255); test::eq(f3.frame.rgba8[2][1], (char) 255);
    test::eq(f3.frame.rgba8[2][2], (char) 0);

    test::@error(img.anim.next(), image::NO_MORE_FRAMES);
}

fn void dispose_previous_on_frame0_acts_as_background() @test
{
    char[] data = $embed("data/apng_dispose_frame0_previous_as_background.png");
    Image img = png::decode(mem, data)!!;
    defer img.destroy();

    test::@check(img.anim != null);

    // Frame 0 (PREVIOUS): [Red, Red]
    NextFrame f0 = img.anim.next()!!;
    test::eq(f0.frame.rgba8[0][0], (char) 255);
    test::eq(f0.frame.rgba8[1][0], (char) 255);

    // Frame 1: Frame 0 cleared to transparent black, then (1,0)=Green -> [(0,0,0,0), Green]
    NextFrame f1 = img.anim.next()!!;
    test::eq(f1.frame.rgba8[0][0], (char) 0);
    test::eq(f1.frame.rgba8[0][1], (char) 0);
    test::eq(f1.frame.rgba8[0][2], (char) 0);
    test::eq(f1.frame.rgba8[0][3], (char) 0);

    test::eq(f1.frame.rgba8[1][0], (char) 0);
    test::eq(f1.frame.rgba8[1][1], (char) 255);
    test::eq(f1.frame.rgba8[1][2], (char) 0);
    test::eq(f1.frame.rgba8[1][3], (char) 255);
}

fn void bad_dispose_op_rejected() @test
{
    char[] data = $embed("data/apng_bad_dispose_op_3.png");
    test::@error(png::decode(mem, data), png::CORRUPT_PNG);
}
