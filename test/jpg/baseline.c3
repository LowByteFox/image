module test::jpg::baseline;

import std::gfx::image;
import std::gfx::image::jpg @public;

fn void valid_1x1_ycbcr444() @test
{
    char[] data = $embed("data/valid_1x1_ycbcr444.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.JPEG);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 3);

    // YCbCr(200, 100, 160) -> (245, 187, 150)
    test::eq(img.data[0], (char) 245);
    test::eq(img.data[1], (char) 187);
    test::eq(img.data[2], (char) 150);
}

fn void valid_16x16_ycbcr444_four_quadrants() @test
{
    char[] data = $embed("data/valid_16x16_ycbcr444_quads.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 16 * 16 * 3);

    // Top-left (0,0): YCbCr(180, 128, 200) -> (255, 129, 180)
    sz tl = (0 * 16 + 0) * 3;
    test::eq(img.data[tl + 0], (char) 255);
    test::eq(img.data[tl + 1], (char) 129);
    test::eq(img.data[tl + 2], (char) 180);

    // Top-right (12,0): YCbCr(180, 60, 80) -> (113, 238, 60)
    sz tr = (0 * 16 + 12) * 3;
    test::eq(img.data[tr + 0], (char) 113);
    test::eq(img.data[tr + 1], (char) 238);
    test::eq(img.data[tr + 2], (char) 60);

    // Bottom-left (0,12): YCbCr(100, 220, 128) -> (100, 68, 255)
    sz bl = (12 * 16 + 0) * 3;
    test::eq(img.data[bl + 0], (char) 100);
    test::eq(img.data[bl + 1], (char) 68);
    test::eq(img.data[bl + 2], (char) 255);

    // Bottom-right (12,12): YCbCr(220, 80, 140) -> (237, 228, 135)
    sz br = (12 * 16 + 12) * 3;
    test::eq(img.data[br + 0], (char) 237);
    test::eq(img.data[br + 1], (char) 228);
    test::eq(img.data[br + 2], (char) 135);
}

fn void valid_16x16_ycbcr420_bright_chroma() @test
{
    char[] data = $embed("data/valid_16x16_ycbcr420_bright_chroma.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 16 * 16 * 3);

    // TL Y=50, Cb=200, Cr=200 -> (151, 0, 178)
    sz tl = (2 * 16 + 2) * 3;
    test::eq(img.data[tl + 0], (char) 151);
    test::eq(img.data[tl + 1], (char) 0);
    test::eq(img.data[tl + 2], (char) 178);

    // TR Y=120, Cb=200, Cr=200 -> (221, 44, 248)
    sz tr = (2 * 16 + 12) * 3;
    test::eq(img.data[tr + 0], (char) 221);
    test::eq(img.data[tr + 1], (char) 44);
    test::eq(img.data[tr + 2], (char) 248);

    // BL Y=180, Cb=200, Cr=200 -> (255, 104, 255)
    sz bl = (12 * 16 + 2) * 3;
    test::eq(img.data[bl + 0], (char) 255);
    test::eq(img.data[bl + 1], (char) 104);
    test::eq(img.data[bl + 2], (char) 255);

    // BR Y=240, Cb=200, Cr=200 -> (255, 164, 255)
    sz br = (12 * 16 + 12) * 3;
    test::eq(img.data[br + 0], (char) 255);
    test::eq(img.data[br + 1], (char) 164);
    test::eq(img.data[br + 2], (char) 255);
}

fn void valid_16x8_ycbcr422_horizontal_resampling() @test
{
    char[] data = $embed("data/valid_16x8_ycbcr422.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 16 * 8 * 3);

    // Left (Y=60, Cb=180, Cr=90) -> (7, 69, 152)
    test::eq(img.data[0], (char) 7);
    test::eq(img.data[1], (char) 69);
    test::eq(img.data[2], (char) 152);

    // Right (Y=200, Cb=180, Cr=90) -> (147, 209, 255)
    sz r = 12 * 3;
    test::eq(img.data[r + 0], (char) 147);
    test::eq(img.data[r + 1], (char) 209);
    test::eq(img.data[r + 2], (char) 255);
}

fn void valid_8x16_ycbcr440_vertical_resampling() @test
{
    char[] data = $embed("data/valid_8x16_ycbcr440.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 16 * 3);

    // Top (Y=60, Cb=90, Cr=180) -> (133, 36, 0)
    test::eq(img.data[0], (char) 133);
    test::eq(img.data[1], (char) 36);
    test::eq(img.data[2], (char) 0);

    // Bottom (Y=200, Cb=90, Cr=180) -> (255, 176, 133)
    sz b = (12 * 8 + 0) * 3;
    test::eq(img.data[b + 0], (char) 255);
    test::eq(img.data[b + 1], (char) 176);
    test::eq(img.data[b + 2], (char) 133);
}

fn void valid_8x8_rgb_component_ids() @test
{
    char[] data = $embed("data/valid_8x8_rgb_comp_ids.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);

    test::eq(img.data[0], (char) 40);
    test::eq(img.data[1], (char) 150);
    test::eq(img.data[2], (char) 220);
}

fn void valid_8x8_adobe_app14_rgb() @test
{
    char[] data = $embed("data/valid_8x8_app14_rgb.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);

    test::eq(img.data[0], (char) 30);
    test::eq(img.data[1], (char) 140);
    test::eq(img.data[2], (char) 210);
}

fn void valid_8x8_adobe_app14_cmyk_outputs_rgb() @test
{
    char[] data = $embed("data/valid_8x8_app14_cmyk.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.data.len, 8 * 8 * 3);

    // CMYK(200, 100, 50, 128) -> blinn_8x8 -> (100, 50, 25)
    test::eq(img.data[0], (char) 100);
    test::eq(img.data[1], (char) 50);
    test::eq(img.data[2], (char) 25);
}

fn void valid_8x8_adobe_app14_ycck_outputs_rgb() @test
{
    char[] data = $embed("data/valid_8x8_app14_ycck.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.data.len, 8 * 8 * 3);

    // YCCK(100, 128, 128, 200) -> blinn_8x8(255 - 100, 200) = 122
    test::eq(img.data[0], (char) 122);
    test::eq(img.data[1], (char) 122);
    test::eq(img.data[2], (char) 122);
}

fn void valid_8x8_gray_16bit_dqt() @test
{
    char[] data = $embed("data/valid_8x8_gray_dqt16.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data[0], (char) 192);
    test::eq(img.data[63], (char) 192);
}

fn void valid_24x8_gray_restart_interval_dri1() @test
{
    char[] data = $embed("data/valid_24x8_gray_dri1.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 24);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data.len, 24 * 8);

    test::eq(img.data[0], (char) 40);
    test::eq(img.data[8], (char) 128);
    test::eq(img.data[16], (char) 220);
    test::eq(img.data[7 * 24 + 23], (char) 220);
}

fn void valid_8x8_noninterleaved_three_scans_rgb() @test
{
    char[] data = $embed("data/valid_8x8_noninterleaved_rgb.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);

    test::eq(img.data[0], (char) 55);
    test::eq(img.data[1], (char) 165);
    test::eq(img.data[2], (char) 235);
}

fn void valid_8x8_gray_slow_path_ac_coefficient() @test
{
    char[] data = $embed("data/valid_8x8_gray_slow_ac.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);

    char[8] expected_row = { 180, 172, 157, 138, 118, 99, 84, 76 };
    for (int y = 0; y < 8; y++)
    {
        for (int x = 0; x < 8; x++)
        {
            test::eq(img.data[y * 8 + x], expected_row[x]);
        }
    }
}

fn void valid_8x8_gray_trailing_stuffed_junk_before_eoi() @test
{
    char[] data = $embed("data/valid_8x8_gray_trailing_stuffed_junk.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data[0], (char) 150);
    test::eq(img.data[63], (char) 150);
}
