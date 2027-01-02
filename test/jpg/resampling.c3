module test::jpg::resampling;

import std::gfx::image;
import std::gfx::image::jpg @public;

fn void generic_411_32x8_hs4_vs1() @test
{
    char[] data = $embed("data/res_generic_411_32x8.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 32 * 8 * 3);

    // Block 0 (x=0): (0, 56, 97)
    test::eq(img.data[0], (char) 0);
    test::eq(img.data[1], (char) 56);
    test::eq(img.data[2], (char) 97);

    // Block 1 (x=10): (47, 116, 157)
    sz b1 = 10 * 3;
    test::eq(img.data[b1 + 0], (char) 47);
    test::eq(img.data[b1 + 1], (char) 116);
    test::eq(img.data[b1 + 2], (char) 157);

    // Block 2 (x=20): (107, 176, 217)
    sz b2 = 20 * 3;
    test::eq(img.data[b2 + 0], (char) 107);
    test::eq(img.data[b2 + 1], (char) 176);
    test::eq(img.data[b2 + 2], (char) 217);

    // Block 3 (x=31, y=7): (167, 236, 255)
    sz end = (7 * 32 + 31) * 3;
    test::eq(img.data[end + 0], (char) 167);
    test::eq(img.data[end + 1], (char) 236);
    test::eq(img.data[end + 2], (char) 255);
}

fn void generic_411_1x1_exact_linebuf_overhang() @test
{
    char[] data = $embed("data/res_generic_411_1x1.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 225);
    test::eq(img.data[1], (char) 167);
    test::eq(img.data[2], (char) 130);
}

fn void generic_311_24x8_hs3_vs1() @test
{
    char[] data = $embed("data/res_generic_311_24x8.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 24);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 24 * 8 * 3);

    test::eq(img.data[0], (char) 123);
    test::eq(img.data[1], (char) 13);
    test::eq(img.data[2], (char) 50);

    sz b1 = 10 * 3;
    test::eq(img.data[b1 + 0], (char) 203);
    test::eq(img.data[b1 + 1], (char) 93);
    test::eq(img.data[b1 + 2], (char) 130);

    sz b2 = 20 * 3;
    test::eq(img.data[b2 + 0], (char) 255);
    test::eq(img.data[b2 + 1], (char) 173);
    test::eq(img.data[b2 + 2], (char) 210);
}

fn void generic_4x4_32x32_hs4_vs4() @test
{
    char[] data = $embed("data/res_generic_4x4_32x32.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 32);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 32 * 32 * 3);

    test::eq(img.data[0], (char) 99);
    test::eq(img.data[1], (char) 20);
    test::eq(img.data[2], (char) 0);

    sz m0 = (15 * 32 + 15) * 3;
    test::eq(img.data[m0 + 0], (char) 159);
    test::eq(img.data[m0 + 1], (char) 80);
    test::eq(img.data[m0 + 2], (char) 50);

    sz m3 = (16 * 32 + 16) * 3;
    test::eq(img.data[m3 + 0], (char) 219);
    test::eq(img.data[m3 + 1], (char) 140);
    test::eq(img.data[m3 + 2], (char) 110);

    sz end = (31 * 32 + 31) * 3;
    test::eq(img.data[end + 0], (char) 255);
    test::eq(img.data[end + 1], (char) 200);
    test::eq(img.data[end + 2], (char) 170);
}

fn void resample_h2_2x2_wlores1_single_sample() @test
{
    char[] data = $embed("data/res_h2_2x2_wlores1.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.data.len, 2 * 2 * 3);
    for (sz i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 3 + 0], (char) 237);
        test::eq(img.data[i * 3 + 1], (char) 122);
        test::eq(img.data[i * 3 + 2], (char) 65);
    }
}

fn void resample_h2_3x2_wlores2_odd_width() @test
{
    char[] data = $embed("data/res_h2_3x2_wlores2.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 3);
    test::eq(img.height, 2);
    test::eq(img.data.len, 3 * 2 * 3);
    test::eq(img.data[0], (char) 237);
    test::eq(img.data[1], (char) 122);
    test::eq(img.data[2], (char) 65);
    sz end = (1 * 3 + 2) * 3;
    test::eq(img.data[end + 0], (char) 237);
    test::eq(img.data[end + 1], (char) 122);
    test::eq(img.data[end + 2], (char) 65);
}

fn void resample_h2_32x8_polyphase_chroma_edge() @test
{
    char[] data = $embed("data/res_h2_32x8_chroma_edge.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 8);
    // Left interior (x=0): (229, 100, 8)
    test::eq(img.data[0], (char) 229);
    test::eq(img.data[1], (char) 100);
    test::eq(img.data[2], (char) 8);

    // Filtered transition across MCU boundary at x=15 and x=16
    sz x15 = 15 * 3;
    test::eq(img.data[x15 + 0], (char) 180);
    test::eq(img.data[x15 + 1], (char) 113);
    test::eq(img.data[x15 + 2], (char) 70);

    sz x16 = 16 * 3;
    test::eq(img.data[x16 + 0], (char) 82);
    test::eq(img.data[x16 + 1], (char) 139);
    test::eq(img.data[x16 + 2], (char) 194);

    // Right interior (x=31): (33, 152, 255)
    sz end = (7 * 32 + 31) * 3;
    test::eq(img.data[end + 0], (char) 33);
    test::eq(img.data[end + 1], (char) 152);
    test::eq(img.data[end + 2], (char) 255);
}

fn void resample_v2_8x32_vertical_chroma_edge() @test
{
    char[] data = $embed("data/res_v2_8x32_chroma_edge.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 32);
    // Top interior (y=0): (229, 100, 8)
    test::eq(img.data[0], (char) 229);
    test::eq(img.data[1], (char) 100);
    test::eq(img.data[2], (char) 8);

    // Filtered vertical transition at y=15 and y=16
    sz y15 = (15 * 8) * 3;
    test::eq(img.data[y15 + 0], (char) 180);
    test::eq(img.data[y15 + 1], (char) 113);
    test::eq(img.data[y15 + 2], (char) 70);

    sz y16 = (16 * 8) * 3;
    test::eq(img.data[y16 + 0], (char) 82);
    test::eq(img.data[y16 + 1], (char) 139);
    test::eq(img.data[y16 + 2], (char) 194);

    // Bottom interior (y=31): (33, 152, 255)
    sz end = (31 * 8 + 7) * 3;
    test::eq(img.data[end + 0], (char) 33);
    test::eq(img.data[end + 1], (char) 152);
    test::eq(img.data[end + 2], (char) 255);
}

fn void resample_hv2_1x1_minimal() @test
{
    char[] data = $embed("data/res_hv2_1x1.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 1);
    test::eq(img.height, 1);
    test::eq(img.data.len, 3);
    test::eq(img.data[0], (char) 239);
    test::eq(img.data[1], (char) 163);
    test::eq(img.data[2], (char) 113);
}

fn void resample_hv2_2x2_wlores1() @test
{
    char[] data = $embed("data/res_hv2_2x2_wlores1.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 2);
    test::eq(img.height, 2);
    test::eq(img.data.len, 2 * 2 * 3);
    for (sz i = 0; i < 4; i++)
    {
        test::eq(img.data[i * 3 + 0], (char) 239);
        test::eq(img.data[i * 3 + 1], (char) 163);
        test::eq(img.data[i * 3 + 2], (char) 113);
    }
}

fn void resample_hv2_32x32_2d_polyphase_chroma_grid() @test
{
    char[] data = $embed("data/res_hv2_32x32_chroma_grid.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 32);
    test::eq(img.height, 32);
    test::eq(img.data.len, 32 * 32 * 3);

    // 4 quadrant interiors
    test::eq(img.data[0], (char) 255);
    test::eq(img.data[1], (char) 93);
    test::eq(img.data[2], (char) 0);

    sz tr = (4 * 32 + 28) * 3;
    test::eq(img.data[tr + 0], (char) 5);
    test::eq(img.data[tr + 1], (char) 159);
    test::eq(img.data[tr + 2], (char) 255);

    sz bl = (28 * 32 + 4) * 3;
    test::eq(img.data[bl + 0], (char) 229);
    test::eq(img.data[bl + 1], (char) 52);
    test::eq(img.data[bl + 2], (char) 255);

    sz end = (31 * 32 + 31) * 3;
    test::eq(img.data[end + 0], (char) 33);
    test::eq(img.data[end + 1], (char) 200);
    test::eq(img.data[end + 2], (char) 8);

    // 2x2 center junction across all 4 chroma MCUs: (15,15), (16,15), (15,16), (16,16)
    sz m0 = (15 * 32 + 15) * 3;
    test::eq(img.data[m0 + 0], (char) 191);
    test::eq(img.data[m0 + 1], (char) 104);
    test::eq(img.data[m0 + 2], (char) 87);

    sz m1 = (15 * 32 + 16) * 3;
    test::eq(img.data[m1 + 0], (char) 72);
    test::eq(img.data[m1 + 1], (char) 147);
    test::eq(img.data[m1 + 2], (char) 176);

    sz m2 = (16 * 32 + 15) * 3;
    test::eq(img.data[m2 + 0], (char) 184);
    test::eq(img.data[m2 + 1], (char) 94);
    test::eq(img.data[m2 + 2], (char) 158);

    sz m3 = (16 * 32 + 16) * 3;
    test::eq(img.data[m3 + 0], (char) 79);
    test::eq(img.data[m3 + 1], (char) 157);
    test::eq(img.data[m3 + 2], (char) 105);
}

fn void colorspace_4comp_no_app14_treated_as_ycbcr() @test
{
    char[] data = $embed("data/cs_4comp_no_app14_ycbcr.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);
    test::eq(img.data[0], (char) 245);
    test::eq(img.data[1], (char) 187);
    test::eq(img.data[2], (char) 150);
}

fn void colorspace_4comp_app14_transform1_treated_as_ycbcr() @test
{
    char[] data = $embed("data/cs_4comp_app14_t1_ycbcr.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);
    test::eq(img.data[0], (char) 245);
    test::eq(img.data[1], (char) 187);
    test::eq(img.data[2], (char) 150);
}

fn void colorspace_3comp_jfif_overrides_app14_zero() @test
{
    char[] data = $embed("data/cs_3comp_jfif_overrides_app14_0.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGB);
    // JFIF overrides APP14=0 -> decoded as YCbCr(200,100,160) -> (245,187,150), NOT raw RGB (200,100,160)
    test::eq(img.data[0], (char) 245);
    test::eq(img.data[1], (char) 187);
    test::eq(img.data[2], (char) 150);
}

fn void colorspace_3comp_rgb_ids_override_jfif() @test
{
    char[] data = $embed("data/cs_3comp_rgb_ids_with_jfif.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data[0], (char) 45);
    test::eq(img.data[1], (char) 155);
    test::eq(img.data[2], (char) 225);
}

fn void colorspace_4comp_cmyk_subsampled_420() @test
{
    char[] data = $embed("data/cs_4comp_cmyk_420.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 16 * 16 * 3);

    test::eq(img.data[0], (char) 157);
    test::eq(img.data[1], (char) 94);
    test::eq(img.data[2], (char) 63);

    sz tr = (2 * 16 + 12) * 3;
    test::eq(img.data[tr + 0], (char) 78);
    test::eq(img.data[tr + 1], (char) 94);
    test::eq(img.data[tr + 2], (char) 63);

    sz bl = (12 * 16 + 2) * 3;
    test::eq(img.data[bl + 0], (char) 98);
    test::eq(img.data[bl + 1], (char) 47);
    test::eq(img.data[bl + 2], (char) 31);

    sz br = (12 * 16 + 12) * 3;
    test::eq(img.data[br + 0], (char) 20);
    test::eq(img.data[br + 1], (char) 47);
    test::eq(img.data[br + 2], (char) 31);
}

fn void colorspace_4comp_progressive_cmyk() @test
{
    char[] data = $embed("data/cs_4comp_prog_cmyk.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.data.len, 8 * 8 * 3);
    test::eq(img.data[0], (char) 100);
    test::eq(img.data[1], (char) 50);
    test::eq(img.data[2], (char) 25);
}
