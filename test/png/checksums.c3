module test::png::checksums;

import std::gfx::image;
import std::gfx::image::png;

fn void assert_rejected_after_header(char[] data, String label) @local
{
    Image? res = png::decode(mem, data);
    if (try img = res)
    {
        alloc::free(mem, img.data);
        test::@check(false, "expected checksum error for %s, but decode succeeded", label);
        return;
    }
    if (catch err = res)
    {
        test::@check(err != png::NOT_PNG,
            "expected %s to fail checksum check, but got NOT_PNG", label);
    }
}

// =========================================================================
// Chunk CRC-32 validation (PNG spec §5.5: IEEE CRC-32 over chunk type + data)
// =========================================================================

fn void bad_crc_on_ihdr_rejected() @test
{
    char[] data = $embed("data/crc_bad_ihdr.png");
    assert_rejected_after_header(data, "IHDR with corrupted CRC-32");
}

fn void bad_crc_on_plte_rejected() @test
{
    char[] data = $embed("data/crc_bad_plte.png");
    assert_rejected_after_header(data, "PLTE with corrupted CRC-32");
}

fn void bad_crc_on_idat_rejected() @test
{
    char[] data = $embed("data/crc_bad_idat.png");
    assert_rejected_after_header(data, "IDAT with corrupted CRC-32");
}

fn void bad_crc_on_iend_rejected() @test
{
    char[] data = $embed("data/crc_bad_iend.png");
    assert_rejected_after_header(data, "IEND with corrupted CRC-32");
}

fn void bad_crc_on_ancillary_text_rejected() @test
{
    char[] data = $embed("data/crc_bad_ancillary_text.png");
    assert_rejected_after_header(data, "ancillary tEXt chunk with corrupted CRC-32");
}

// =========================================================================
// Zlib Adler-32 validation (RFC 1950 §2.2: big-endian Adler-32 over expanded data)
// =========================================================================

fn void bad_adler32_single_idat_rejected() @test
{
    char[] data = $embed("data/adler_bad_single_idat.png");
    assert_rejected_after_header(data, "single IDAT with corrupted Adler-32 trailer");
}

fn void bad_adler32_multi_idat_rejected() @test
{
    char[] data = $embed("data/adler_bad_multi_idat.png");
    assert_rejected_after_header(data, "multi-IDAT stream with corrupted Adler-32 trailer");
}
