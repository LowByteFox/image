module test::jpg::progressive;

import std::gfx::image;
import std::gfx::image::jpg @public;

fn void valid_8x8_progressive_gray_dc_only() @test
{
    char[] data = $embed("data/valid_8x8_prog_gray_dc_only.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.type, image::GfxType.JPEG);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.data.len, 64);
    test::eq(img.data[0], (char) 200);
    test::eq(img.data[63], (char) 200);
}

fn void valid_8x8_progressive_gray_dc_ac_and_refinement() @test
{
    char[] data = $embed("data/valid_8x8_prog_gray_dc_ac_refine.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 8);
    test::eq(img.height, 8);
    test::eq(img.channel, image::GfxChannel.GRAY);
    test::eq(img.data.len, 64);

    char[8] expected_r0 = { 167, 166, 164, 162, 160, 157, 156, 155 };
    char[8] expected_r7 = { 177, 176, 174, 172, 169, 167, 165, 164 };

    for (int x = 0; x < 8; x++)
    {
        test::eq(img.data[0 * 8 + x], expected_r0[x]);
        test::eq(img.data[7 * 8 + x], expected_r7[x]);
    }
}

fn void valid_16x16_progressive_ycbcr420_interleaved_dc_refine() @test
{
    char[] data = $embed("data/valid_16x16_prog_ycbcr420.jpg");
    GfxImage img = jpg::decode(mem, data)!!;
    defer img.destroy();

    test::eq(img.width, 16);
    test::eq(img.height, 16);
    test::eq(img.channel, image::GfxChannel.RGB);
    test::eq(img.depth, image::GfxDepth.U8);
    test::eq(img.data.len, 16 * 16 * 3);

    // TL (Y=69, Cb=169, Cr=99) -> (28, 76, 142)
    sz tl = (2 * 16 + 2) * 3;
    test::eq(img.data[tl + 0], (char) 28);
    test::eq(img.data[tl + 1], (char) 76);
    test::eq(img.data[tl + 2], (char) 142);

    // TR (Y=148, Cb=169, Cr=99) -> (107, 155, 221)
    sz tr = (2 * 16 + 12) * 3;
    test::eq(img.data[tr + 0], (char) 107);
    test::eq(img.data[tr + 1], (char) 155);
    test::eq(img.data[tr + 2], (char) 221);

    // BL (Y=169, Cb=169, Cr=99) -> (128, 176, 242)
    sz bl = (12 * 16 + 2) * 3;
    test::eq(img.data[bl + 0], (char) 128);
    test::eq(img.data[bl + 1], (char) 176);
    test::eq(img.data[bl + 2], (char) 242);

    // BR (Y=208, Cb=169, Cr=99) -> (167, 215, 255)
    sz br = (12 * 16 + 12) * 3;
    test::eq(img.data[br + 0], (char) 167);
    test::eq(img.data[br + 1], (char) 215);
    test::eq(img.data[br + 2], (char) 255);
}
