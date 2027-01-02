/* SPDX-License-Identifier: ISC */
module std::gfx::image::jpg;
/*
 * Dear future maintainer (and especially future me):
 *
 * This file took 7+ hours, 1,780 lines, 22 bugs, and a piece of my soul to port
 * from stb_image.h. It passes 140 JPEG tests bit-for-bit with zero leaks.
 *
 * Please do not touch it. Do not "clean it up." Do not make direct eye contact
 * with `&jpeg.huff_dc + hd` or `w2 * y2 * x2`. If you break something here,
 * increment the counter below as a warning to the next brave traveler:
 *
 *   total_hours_lost_here = 8
 */

import std::io, std::math;

excuse {
    CORRUPT_JPEG,
    EXPECTED_MARKER,
    BAD_DRI_LEN,

    NO_SOF,

    BAD_DQT_TYPE,
    BAD_DQT_TABLE,
    BAD_DHT_HEADER,
    BAD_CODE_LENGTHS,
    BAD_SIZE_LIST,

    BAD_COM_LEN,
    BAD_APP_LEN,

    BAD_SOF_LEN,
    BAD_SOS_LEN,

    BAD_DC_HUFF,
    BAD_AC_HUFF,

    BAD_SOS,
    BAD_HUFFMAN_CODE,

    BAD_DELTA,

    BAD_DNL_LEN,
    BAD_DNL_HEIGHT
}

fn GfxImage? decode(Allocator alloc, char[] data) @inline @private @feat(TESTING)
    => load(alloc, &&io::wrap_bytes(data));

fn GfxImage? read(Allocator alloc, String filename) @inline @private @feat(TESTING)
{
    File file = file::open(filename, "rb")!;
    defer (void) file.close();

    return load(alloc, &file);
}

fn GfxImage? load(Allocator alloc, InStream stream) @private
{
    GfxImage image = {
        .type = JPEG,
        .alloc = alloc,
    };

    Jpeg jpeg;
    jpeg.setup();
    jpeg.info = &image.info;

    defer cleanup(&jpeg, alloc);

    int n, decode_n;
    bool is_rgb;
    jpeg.info.channel = UNKNOWN;

    if (!decode_image(&jpeg, stream, alloc)!)
    {
        cleanup(&jpeg, alloc);
        return CORRUPT_JPEG~;
    }

    n = ((int) jpeg.info.channel) >= 3 ? 3 : 1;

    is_rgb = jpeg.info.channel == RGB && (jpeg.rgb == 3 ||
        (jpeg.app14_color_transform == 0 && !jpeg.jfif));

    if (jpeg.info.channel == RGB && n < 3 && !is_rgb) {
        decode_n = 1;
    } else {
        decode_n = (int) jpeg.info.channel;
    }

    if (decode_n <= 0)
    {
        cleanup(&jpeg, alloc);
        return CORRUPT_JPEG~;
    }

    int k;
    char[] output;
    char[][4] coutput;

    Resample[4] res_comp;

    for (k = 0; k < decode_n; k++)
    {
        Resample *r = &res_comp[k];

        jpeg.img_comp[k].linebuf = alloc::new_array_try(alloc, char, (sz) jpeg.info.width + 3)!;

        r.hs = jpeg.img_h_max / jpeg.img_comp[k].h;
        r.vs = jpeg.img_v_max / jpeg.img_comp[k].v;
        r.ystep = r.vs >> 1;
        r.w_lores = (jpeg.info.width + r.hs - 1) / r.hs;
        r.ypos = 0;
        r.line0 = r.line1 = jpeg.img_comp[k].data;

        switch {
        case r.hs == 1 && r.vs == 1: r.resample = &resample_row_1;
        case r.hs == 1 && r.vs == 2: r.resample = &resample_row_v_2;
        case r.hs == 2 && r.vs == 1: r.resample = &resample_row_h_2;
        case r.hs == 2 && r.vs == 2: r.resample = jpeg.resample_row_hv_2_kernel;
        default: r.resample = &resample_row_generic;
        }
    }

    defer catch if (output) alloc::free(alloc, output);

    output = alloc::new_array_try(alloc, char, (sz) n * jpeg.info.width * jpeg.info.height + 1)!;

    for (int j = 0; j < jpeg.info.height; j++)
    {
        char[] out = output[(sz) n * jpeg.info.width * j..];

        for (k = 0; k < decode_n; k++)
        {
            Resample *r = &res_comp[k];
            bool y_bot = r.ystep >= (r.vs >> 1);
            coutput[k] = r.resample(jpeg.img_comp[k].linebuf,
                y_bot ? r.line1 : r.line0,
                y_bot ? r.line0 : r.line1,
                r.w_lores, r.hs);

            if (++r.ystep >= r.vs)
            {
                r.ystep = 0;
                r.line0 = r.line1;

                if (++r.ypos < jpeg.img_comp[k].y)
                {
                    r.line1 = r.line1[jpeg.img_comp[k].w2..];
                }
            }
        }

        if (n >= 3) {
            char[] y = coutput[0];
            if (jpeg.info.channel == RGB) {
                if (is_rgb) {
                    for (int i = 0; i < jpeg.info.width; i++)
                    {
                        out[0] = y[i];
                        out[1] = coutput[1][i];
                        out[2] = coutput[2][i];
                        out[3] = 255;
                        out = out[n..];
                    }
                } else {
                    jpeg.ycbcr_to_rgb_kernel(out, y, coutput[1], coutput[2],
                        jpeg.info.width, n);
                }
            } else if (jpeg.info.channel == RGBA) {
                if (jpeg.app14_color_transform == 0) { /* CMYK */
                    for (int i = 0; i < jpeg.info.width; i++)
                    {
                        char m = coutput[3][i];
                        out[0] = blinn_8x8(coutput[0][i], m);
                        out[1] = blinn_8x8(coutput[1][i], m);
                        out[2] = blinn_8x8(coutput[2][i], m);
                        out[3] = 255;
                        out = out[n..];
                    }
                } else if (jpeg.app14_color_transform == 2) { /* YCCK */
                    jpeg.ycbcr_to_rgb_kernel(out, y, coutput[1], coutput[2],
                        jpeg.info.width, n);

                    for (int i = 0; i < jpeg.info.width; i++)
                    {
                        char m = coutput[3][i];
                        out[0] = blinn_8x8(255 - out[0], m);
                        out[1] = blinn_8x8(255 - out[1], m);
                        out[2] = blinn_8x8(255 - out[2], m);
                        out = out[n..];
                    }
                } else {
                    jpeg.ycbcr_to_rgb_kernel(out, y, coutput[1], coutput[2],
                        jpeg.info.width, n);
                }
            } else {
                for (int i = 0; i < jpeg.info.width; i++)
                {
                    out[0] = out[1] = out[2] = y[i];
                    out[3] = 255;
                    out = out[n..];
                }
            }
        } else {
            if (is_rgb) {
                if (n == 1) {
                    for (int i = 0; i < jpeg.info.width; i++)
                    {
                        out[0] = compute_y(coutput[0][i], coutput[1][i],
                            coutput[2][i]);
                        out = out[1..];
                    }
                } else {
                    for (int i = 0; i < jpeg.info.width; i++)
                    {
                        out[0] = compute_y(coutput[0][i], coutput[1][i],
                            coutput[2][i]);
                        out[1] = 255;
                        out = out[2..];
                    }
                }
            } else if (jpeg.info.channel == RGBA && jpeg.app14_color_transform == 0) {
                for (int i = 0; i < jpeg.info.width; i++)
                {
                    char m = coutput[3][i];
                    char r = blinn_8x8(coutput[0][i], m);
                    char g = blinn_8x8(coutput[1][i], m);
                    char b = blinn_8x8(coutput[2][i], m);
                    out[0] = compute_y(r, g, b);
                    out[1] = 255;
                    out = out[n..];
                }
            } else if (jpeg.info.channel == RGBA && jpeg.app14_color_transform == 2) {
                for (int i = 0; i < jpeg.info.width; i++)
                {
                    out[0] = blinn_8x8(255 - coutput[0][i], coutput[3][i]);
                    out[1] = 255;
                    out = out[n..];
                }
            } else {
                char[] y = coutput[0];

                if (n == 1) {
                    for (int i = 0; i < jpeg.info.width; i++) out[i] = y[i];
                } else {
                    for (int i = 0; i < jpeg.info.width; i++)
                    {
                        out[0] = y[i];
                        out[1] = 255;

                        out = out[2..];
                    }
                }
            }
        }
    }

    image.data = (GfxFrame) output[:(sz) n * jpeg.info.width * jpeg.info.height];
    image.depth = U8;
    image.channel = n == 3 ? RGB : GRAY;

    return image;
}

/* utils */
const FAST_BITS = 9;

struct Resample {
    ResampleRowFunc resample;
    char[] line0, line1;

    int hs, vs;
    int w_lores;
    int ystep;
    int ypos;
}

alias ResampleRowFunc = fn char[](char[] out, char[] in0, char[] in1, int w, int hs);

struct Huffman @local {
    char[1 << FAST_BITS] fast;
    ushort[256] code;
    char[256] values;
    char[257] size;
    uint[18] maxcode;
    int[17] delta;
}

struct Component @local {
    int id;
    int h, v;
    int tq;
    int hd, ha;
    int dc_pred;

    int x, y, w2, h2;
    char[] data;
    void* raw_data, raw_coeff;
    char[] linebuf;
    short[] coeff;
    int coeff_w, coeff_h;
}

struct Jpeg @local {
    Huffman[4] huff_dc;
    Huffman[4] huff_ac;
    ushort[64][4] dequant;
    short[1 << FAST_BITS][4] fast_ac;

    int img_h_max, img_v_max;
    int img_mcu_x, img_mcu_y;
    int img_mcu_w, img_mcu_h;

    Component[4] img_comp;

    uint code_buffer;
    int code_bits;
    char marker;
    bool nomore;

    bool progressive;
    int spec_start;
    int spec_end;
    int succ_high;
    int succ_low;
    int eob_run;
    bool jfif;
    int app14_color_transform;
    int rgb;

    int scan_n;
    int img_n;
    int[4] order;
    int restart_interval, todo;

    GfxInfo *info;

    IdctBlock idct_block_kernel;
    YCbCrToRGB ycbcr_to_rgb_kernel;
    ResampleRowFunc resample_row_hv_2_kernel;
}

alias IdctBlock = fn void(char[] out, int out_stride, short[] data);
alias YCbCrToRGB = fn void(char[] out, char *y, char *pcb, char *pcr, int count,
    int step);

const MARKER_NONE = 0xff;

macro dnl(x) @local => x == 0xdc;
macro soi(x) @local => x == 0xd8;
macro eoi(x) @local => x == 0xd9;
macro sof(x) @local => x == 0xc0 || x == 0xc1 || x == 0xc2;
macro sos(x) @local => x == 0xda;

macro sof_progressive(x) => x == 0xc2;

fn char compute_y(int r, int g, int b) @local
{
    return (char) (((r * 77) + (g * 150) + (29 * b)) >> 8);
}

fn char blinn_8x8(char x, char y) @local
{
    uint t = (uint) x * (uint) y + 128;
    return (char) ((t + (t >> 8)) >> 8);
}

fn char[] resample_row_1(char[] out, char[] in_near, char[] in_far, int w,
    int hs) @local => in_near;

fn char[] resample_row_v_2(char[] out, char[] in_near, char[] in_far, int w,
    int hs) @local
{
    for (int i = 0; i < w; i++) out[i] = div4(3 * (int) in_near[i] + (int) in_far[i] + 2);

    return out;
}

fn char[] resample_row_h_2(char[] out, char[] in_near, char[] in_far, int w,
    int hs) @local
{
    char[] input = in_near;

    if (w == 1) {
        out[0] = out[1] = input[0];
        return out;
    }

    out[0] = input[0];
    out[1] = div4((int) input[0] * 3 + (int) input[1] + 2);

    int i;
    for (i = 1; i < w - 1; i++)
    {
        int n = 3 * input[i] + 2;
        out[i * 2 + 0] = div4(n + (int) input[i - 1]);
        out[i * 2 + 1] = div4(n + (int) input[i + 1]);
    }

    out[i * 2 + 0] = div4((int) input[w - 2] * 3 + (int) input[w - 1] + 2);
    out[i * 2 + 1] = (int) input[w - 1];

    return out;
}

fn char[] resample_row_generic(char[] out, char[] in_near, char[] in_far, int w,
    int hs) @local
{
    for (int i = 0; i < w; i++)
    {
        for (int j = 0; j < hs; j++)
        {
            out[i * hs + j] = in_near[i];
        }
    }

    return out;
}

fn bool? decode_image(Jpeg *jpeg, InStream stream, Allocator alloc) @local
{
    int m;
    bool got_data;

    for (m = 0; m < 4; m++)
    {
        jpeg.img_comp[m].raw_data = null;
        jpeg.img_comp[m].raw_coeff = null;
    }

    jpeg.restart_interval = 0;
    decode_header(jpeg, stream, alloc, false)!;

    m = get_marker(jpeg, stream)!;
    while (!eoi(m))
    {
        if (sos(m)) {
            got_data = true;

            if (!process_scan_header(jpeg, stream)!) return false;
            if (!parse_entropy_coded_data(jpeg, stream)!) return false;

            if (jpeg.marker == MARKER_NONE) {
                jpeg.marker = skip_junk_at_end(jpeg, stream)!;
            }

            m = get_marker(jpeg, stream)!;
            if (restart(m)) m = get_marker(jpeg, stream)!;
        } else if (dnl(m)) {
            int ld = io::read_be_short(stream)!;
            uint nl = io::read_be_ushort(stream)!;

            if (ld != 4) return BAD_DNL_LEN~;
            if (nl != (uint) jpeg.info.height) return BAD_DNL_HEIGHT~;

            m = get_marker(jpeg, stream)!;
        } else {
            if (!process_marker(jpeg, stream, m)!) return false;
            m = get_marker(jpeg, stream)!;
        }
    }

    if (jpeg.progressive) finish(jpeg);
    return got_data;
}

fn void dequantize(short[] data, ushort[] dequant)
{
    for (int i = 0; i < 64; i++) data[i] *= (short) dequant[i];
}

fn void finish(Jpeg *jpeg) @local
{
    if (jpeg.progressive)
    {
        for (int n = 0; n < jpeg.info.channel.pixel_sz; n++)
        {
            int w = (jpeg.img_comp[n].x + 7) >> 3;
            int h = (jpeg.img_comp[n].y + 7) >> 3;

            for (int j = 0; j < h; j++)
            {
                for (int i = 0; i < w; i++)
                {
                    short[] data = jpeg.img_comp[n].coeff[64 * (i + j * jpeg.img_comp[n].coeff_w)..];

                    dequantize(data, &jpeg.dequant[jpeg.img_comp[n].tq]);

                    jpeg.idct_block_kernel(jpeg.img_comp[n].data[jpeg.img_comp[n].w2 * j * 8 + i * 8..],
                        jpeg.img_comp[n].w2, data);
                }
            }
        }
    }
}

fn char? skip_junk_at_end(Jpeg *jpeg, InStream stream) @local
{
    while (true)
    {
        char? x = stream.read_byte();
        if (catch err = x)
        {
            if (err == io::EOF) return MARKER_NONE;

            err~!;
        }

        while (x == 0xff)
        {
            char? x2 = stream.read_byte();
            if (catch err = x2)
            {
                if (err == io::EOF) return MARKER_NONE;

                err~!;
            }

            if (x2 != 0x00 && x2 != 0xff) return x2;

            x = x2;
        }
    }
}

fn void reset(Jpeg *jpeg) @local
{
    jpeg.code_bits = 0;
    jpeg.code_buffer = 0;
    jpeg.nomore = false;
    jpeg.img_comp[0].dc_pred = jpeg.img_comp[1].dc_pred = jpeg.img_comp[2].dc_pred =
        jpeg.img_comp[3].dc_pred = 0;
    jpeg.marker = MARKER_NONE;
    jpeg.todo = jpeg.restart_interval ? jpeg.restart_interval : 0x7fffffff;
    jpeg.eob_run = 0;
}

macro restart(x) => x >= 0xd0 && x <= 0xd7;

fn bool? parse_entropy_coded_data(Jpeg *jpeg, InStream stream) @local
{
    reset(jpeg);
    if (!jpeg.progressive) {
        if (jpeg.scan_n == 1) {
            short[64] data @align(16);
            int n = jpeg.order[0];

            /*
             * non-interleaved data, we just need to process one block at a time,
             * in trivial scanline order
             * number of blocks to do just depends on how many actual "pixels" this
             * component has, independent of interleaved MCU blocking and such
             */
            int w = (jpeg.img_comp[n].x + 7) >> 3;
            int h = (jpeg.img_comp[n].y + 7) >> 3;

            for (int j = 0; j < h; j++)
            {
                for (int i = 0; i < w; i++)
                {
                    int ha = jpeg.img_comp[n].ha;
                    int hd = jpeg.img_comp[n].hd;
                    int tq = jpeg.img_comp[n].tq;
                    int w2 = jpeg.img_comp[n].w2;

                    decode_block(jpeg, stream, &data, &jpeg.huff_dc[hd],
                        &jpeg.huff_ac[ha], &jpeg.fast_ac[ha], n, &jpeg.dequant[tq])!;

                    jpeg.idct_block_kernel(jpeg.img_comp[n].data[w2 * j * 8 + i * 8..],
                        w2, &data);

                    if (--jpeg.todo <= 0)
                    {
                        if (jpeg.code_bits < 24) grow_buffer_unsafe(jpeg, stream)!;

                        /*
                         * if it's NOT a restart, then just bail, so we get corrupt data
                         * rather than no data
                         */
                         if (!restart(jpeg.marker)) return true;
                         reset(jpeg);
                    }
                }
            }

            return true;
        } else {
            short[64] data @align(16);

            for (int j = 0; j < jpeg.img_mcu_y; j++)
            {
                for (int i = 0; i < jpeg.img_mcu_x; i++)
                {
                    for (int k = 0; k < jpeg.scan_n; k++)
                    {
                        int n = jpeg.order[k];

                        for (int y = 0; y < jpeg.img_comp[n].v; y++)
                        {
                            for (int x = 0; x < jpeg.img_comp[n].h; x++)
                            {
                                int x2 = (i * jpeg.img_comp[n].h + x) * 8;
                                int y2 = (j * jpeg.img_comp[n].v + y) * 8;

                                int ha = jpeg.img_comp[n].ha;
                                int hd = jpeg.img_comp[n].hd;
                                int tq = jpeg.img_comp[n].tq;
                                int w2 = jpeg.img_comp[n].w2;

                                decode_block(jpeg, stream, &data, &jpeg.huff_dc[hd],
                                    &jpeg.huff_ac[ha], &jpeg.fast_ac[ha], n, 
                                    &jpeg.dequant[tq])!;

                                jpeg.idct_block_kernel(jpeg.img_comp[n].data[w2 * y2 + x2..],
                                    w2, &data);
                            }
                        }
                    }

                    if (--jpeg.todo <= 0)
                    {
                        if (jpeg.code_bits < 24) grow_buffer_unsafe(jpeg, stream)!;
                        if (!restart(jpeg.marker)) return true;

                        reset(jpeg);
                    }
                }
            }

            return true;
        }
    } else {
        if (jpeg.scan_n == 1) {
            int n = jpeg.order[0];
            /*
             * non-interleaved data, we just need to process one block at a time,
             * in trivial scanline order
             * number of blocks to do just depends on how many actual "pixels" this
             * component has, independent of interleaved MCU blocking and such
             */
            int w = (jpeg.img_comp[n].x + 7) >> 3;
            int h = (jpeg.img_comp[n].y + 7) >> 3;

            for (int j = 0; j < h; j++)
            {
                for (int i = 0; i < w; i++)
                {
                    short[] data = jpeg.img_comp[n].coeff[64 * (i + j * jpeg.img_comp[n].coeff_w)..];
                    
                    if (!jpeg.nomore)
                    {
                        if (jpeg.spec_start == 0) {
                            decode_block_prog_dc(jpeg, stream, data, &jpeg.huff_dc[jpeg.img_comp[n].hd], n)!;
                        } else {
                            int ha = jpeg.img_comp[n].ha;
                            decode_block_prog_ac(jpeg, stream, data, &jpeg.huff_ac[ha], &jpeg.fast_ac[ha])!;
                        }
                    }

                    if (--jpeg.todo <= 0)
                    {
                        if (jpeg.code_bits < 24) grow_buffer_unsafe(jpeg, stream)!;
                        if (!restart(jpeg.marker)) return true;

                        reset(jpeg);
                    }
                }
            }

            return true;
        } else {
            for (int j = 0; j < jpeg.img_mcu_y; j++)
            {
                for (int i = 0; i < jpeg.img_mcu_x; i++)
                {
                    for (int k = 0; k < jpeg.scan_n; k++) {
                        int n = jpeg.order[k];

                        for (int y = 0; y < jpeg.img_comp[n].v; y++)
                        {
                            for (int x = 0; x < jpeg.img_comp[n].h; x++)
                            {
                                int x2 = (i * jpeg.img_comp[n].h + x);
                                int y2 = (j * jpeg.img_comp[n].v + y);

                                int hd = jpeg.img_comp[n].hd;

                                short[] data = jpeg.img_comp[n].coeff[64 * (x2 + y2 * jpeg.img_comp[n].coeff_w)..];

                                decode_block_prog_dc(jpeg, stream, data, &jpeg.huff_dc[hd], n)!;
                            }
                        }
                    }

                    if (--jpeg.todo <= 0)
                    {
                        if (jpeg.code_bits < 24) grow_buffer_unsafe(jpeg, stream)!;

                        if (!restart(jpeg.marker)) return true;

                        reset(jpeg);
                    }
                }
            }

            return true;
        }
    }
}

fn int? get_bits(Jpeg *jpeg, InStream stream, int n) @local @inline
{
    uint k;
    if (jpeg.code_bits < n) grow_buffer_unsafe(jpeg, stream)!;
    if (jpeg.code_bits < n) return 0;

    k = lrot(jpeg.code_buffer, n);

    jpeg.code_buffer = k & ~BMASK[n];
    k &= BMASK[n];

    jpeg.code_bits -= n;

    return (int) k;
}

fn int? get_bit(Jpeg *jpeg, InStream stream) @local @inline
{
    uint k;
    if (jpeg.code_bits < 1) grow_buffer_unsafe(jpeg, stream)!;
    if (jpeg.code_bits < 1) return 0;

    k = jpeg.code_buffer;
    jpeg.code_buffer <<= 1;
    jpeg.code_bits--;

    return (int) (k & 0x80000000);
}

fn void? decode_block_prog_ac(Jpeg *jpeg, InStream stream, short[] data,
    Huffman *hac, short[] fac) @local
{
    int k;
    if (jpeg.spec_start == 0) return CORRUPT_JPEG~;

    if (jpeg.succ_high == 0) {
        int shift = jpeg.succ_low;

        if (jpeg.eob_run) {
            jpeg.eob_run--;
            return;
        }

        k = jpeg.spec_start;
        do {
            uint zig;
            int c, r, s;

            if (jpeg.code_bits < 16) grow_buffer_unsafe(jpeg, stream)!;

            c = ((int) jpeg.code_buffer >> (32 - FAST_BITS)) & ((1 << FAST_BITS) - 1);
            r = fac[c];

            if (r) {
                k += (r >> 4) & 15;
                s = r & 15;
                
                if (s > jpeg.code_bits) return BAD_HUFFMAN_CODE~;

                jpeg.code_buffer <<= s;
                jpeg.code_bits -= s;

                zig = DEZIGZAG[k++];
                data[zig] = (short) ((r >> 8) * (1 << shift));
            } else {
                int rs = huff_decode(jpeg, stream, hac)!;
                if (rs < 0) return BAD_HUFFMAN_CODE~;

                s = rs & 15;
                r = rs >> 4;

                if (s == 0) {
                    if (r < 15) {
                        jpeg.eob_run = 1 << r;

                        if (r) jpeg.eob_run += get_bits(jpeg, stream, r)!;
                        
                        jpeg.eob_run--;
                        break;
                    }

                    k += 16;
                } else {
                    k += r;

                    zig = DEZIGZAG[k++];
                    data[zig] = (short) (extend_receive(jpeg, stream, s)! * (1 << shift));
                }
            }
        } while (k <= jpeg.spec_end);
    } else {
        short bit = (short) (1 << jpeg.succ_low);

        if (jpeg.eob_run) {
            jpeg.eob_run--;

            for (k = jpeg.spec_start; k <= jpeg.spec_end; k++)
            {
                short *p = &data[DEZIGZAG[k]];

                if (*p)
                {
                    if (get_bit(jpeg, stream)!)
                    {
                        if ((*p & bit) == 0)
                        {
                            if (*p > 0) {
                                *p += bit;
                            } else {
                                *p -= bit;
                            }
                        }
                    }
                }
            }
        } else {
            k = jpeg.spec_start;

            do {
                int r, s;
                int rs = huff_decode(jpeg, stream, hac)!;

                if (rs < 0) return BAD_HUFFMAN_CODE~;

                s = rs & 15;
                r = rs >> 4;

                if (s == 0) {
                    if (r < 15) {
                        jpeg.eob_run = (1 << r) - 1;

                        if (r) jpeg.eob_run += get_bits(jpeg, stream, r)!;

                        r = 64;
                    } else {
                        /*
                         * r=15 s=0 should write 16 0s, so we just do
                         * a run of 15 0s and then write s (which is 0),
                         * so we don't have to do anything special here
                         */
                    }
                } else {
                    if (s != 1) return BAD_HUFFMAN_CODE~;

                    if (get_bit(jpeg, stream)!) {
                        s = bit;
                    } else {
                        s = -bit;
                    }
                }

                while (k <= jpeg.spec_end) {
                    short *p = &data[DEZIGZAG[k++]];

                    if (*p)
                    {
                        if (get_bit(jpeg, stream)!)
                        {
                            if ((*p & bit) == 0)
                            {
                                if (*p > 0) {
                                    *p += bit;
                                } else {
                                    *p -= bit;
                                }
                            }
                        }
                    } else {
                        if (r == 0) {
                            *p = (short) s;
                            break;
                        }

                        r--;
                    }
                }
            } while (k <= jpeg.spec_end);
        }
    }
}

fn void? decode_block_prog_dc(Jpeg *jpeg, InStream stream, short[] data,
    Huffman *hdc, int b) @local
{
    int diff, dc;
    int t;

    if (jpeg.spec_end != 0) return CORRUPT_JPEG~;

    if (jpeg.code_bits < 16) grow_buffer_unsafe(jpeg, stream)!;

    if (jpeg.succ_high == 0) {
        t = huff_decode(jpeg, stream, hdc)!;
        if (t < 0 || t > 15) return CORRUPT_JPEG~;

        diff = t ? extend_receive(jpeg, stream, t)! : 0;

        dc = jpeg.img_comp[b].dc_pred.overflow_add(diff) ?? BAD_DELTA~!;
        jpeg.img_comp[b].dc_pred = dc;

        long dc_val = (long) dc * ((long) 1 << jpeg.succ_low);
        if (dc_val < short::min || dc_val > short::max) return CORRUPT_JPEG~;
        data[0] = (short) dc_val;
    } else {

        if (get_bit(jpeg, stream)!) data[0] += (short) (1 << jpeg.succ_low);
    }
}

fn void? grow_buffer_unsafe(Jpeg *jpeg, InStream stream) @local
{
    do {
        uint b = jpeg.nomore ? 0 : stream.read_byte()!;
        if (b == 0xff)
        {
            int c = stream.read_byte()!;

            while (c == 0xff) c = stream.read_byte()!;

            if (c)
            {
                jpeg.marker = (char) c;
                jpeg.nomore = true;
                return;
            }
        }

        jpeg.code_buffer |= b << (24 - jpeg.code_bits);
        jpeg.code_bits += 8;
    } while (jpeg.code_bits <= 24);
}

const uint[17] BMASK ={ 0, 1, 3, 7, 15, 31, 63, 127, 255, 511, 1023, 2047, 4095,
    8191, 16383, 32767, 65535 };

fn int? huff_decode(Jpeg *jpeg, InStream stream, Huffman *h) @inline @local
{
    uint temp;
    int c, k;

    if (jpeg.code_bits < 16) grow_buffer_unsafe(jpeg, stream)!;

    c = ((int) jpeg.code_buffer >> (32 - FAST_BITS)) & ((1 << FAST_BITS) - 1);
    k = h.fast[c];
    if (k < 255)
    {
        int s = h.size[k];
        if (s > jpeg.code_bits) return -1;

        jpeg.code_buffer <<= s;
        jpeg.code_bits -= s;

        return h.values[k];
    }

    /*
     * naive test is to shift the code_buffer down so k bits are
     * valid, then test against maxcode. To speed this up, we've
     * preshifted maxcode left so that it has (16-k) 0s at the
     * end; in other words, regardless of the number of bits, it
     * wants to be compared against something shifted to have 16;
     * that way we don't need to shift inside the loop.
     */
    temp = jpeg.code_buffer >> 16;

    for (k = FAST_BITS + 1;; k++)
    {
        if (temp < h.maxcode[k]) break;
    }

    if (k == 17)
    {
        jpeg.code_bits -= 16;
        return -1;
    }

    if (k > jpeg.code_bits) return -1;

    c = (((int) jpeg.code_buffer >> (32 - k)) & (int) BMASK[k]) + (uint) h.delta[k];
    if (c < 0 || c >= 256) return -1; /* symbol id out of bounds! */

    assert((((jpeg.code_buffer) >> (32 - h.size[c])) & BMASK[h.size[c]]) == h.code[c]);

    jpeg.code_bits -= k;
    jpeg.code_buffer <<= k;
    return h.values[c];
}

macro lrot(x, y) => ((x) << (y)) | ((x) >> (-(y) & 31));

const int[16] JBIAS = { 0, -1, -3, -7, -15, -31, -63, -127, -255, -511, -1023,
    -2047, -4095, -8191, -16383, -32767 };

fn int? extend_receive(Jpeg *jpeg, InStream stream, int n) @local @inline
{
    uint k;
    int sgn;

    if (jpeg.code_bits < n) grow_buffer_unsafe(jpeg, stream)!;
    if (jpeg.code_bits < n) return 0;

    sgn = (int) (jpeg.code_buffer >> 31);
    k = lrot(jpeg.code_buffer, n);
    jpeg.code_buffer = k & ~BMASK[n];
    k &= BMASK[n];
    jpeg.code_bits -= n;

    return (int) k + (JBIAS[n] & (sgn - 1));
}

fn void? decode_block(Jpeg *jpeg, InStream stream, short[] data, Huffman *hdc,
    Huffman *hac, short[] fac, int b, ushort[] dequant) @local
{
    int diff, dc, k;
    int t;

    if (jpeg.code_bits < 16) grow_buffer_unsafe(jpeg, stream)!;

    t = huff_decode(jpeg, stream, hdc)!;
    if (t < 0 || t > 15) return BAD_HUFFMAN_CODE~;

    mem::set(data, 0, 64 * short::size);

    diff = t ? extend_receive(jpeg, stream, t)! : 0;

    dc = jpeg.img_comp[b].dc_pred.overflow_add(diff) ?? BAD_DELTA~!;

    jpeg.img_comp[b].dc_pred = dc;

    long dc_val = (long) dc * dequant[0];
    if (dc_val < short::min || dc_val > short::max) return CORRUPT_JPEG~;
    data[0] = (short) dc_val;

    k = 1;
    do {
        uint zig;
        int c, r, s;

        if (jpeg.code_bits < 16) grow_buffer_unsafe(jpeg, stream)!;

        c = ((int) jpeg.code_buffer >> (32 - FAST_BITS)) & ((1 << FAST_BITS) - 1);
        
        r = fac[c];

        if (r) {
            k += (r >> 4) & 15;
            s = r & 15;

            if (s > jpeg.code_bits) return BAD_HUFFMAN_CODE~;

            jpeg.code_buffer <<= s;
            jpeg.code_bits -= s;

            zig = DEZIGZAG[k++];
            data[zig] = (short) ((r >> 8) * dequant[zig]);
        } else {
            int rs = huff_decode(jpeg, stream, hac)!;
            if (rs < 0) return BAD_HUFFMAN_CODE~;

            s = rs & 15;
            r = rs >> 4;

            if (s == 0) {
                if (rs != 0xf0) break;

                k += 16;
            } else {
                k += r;

                zig = DEZIGZAG[k++];
                data[zig] = (short) (extend_receive(jpeg, stream, s)! * dequant[zig]);
            }
        }
    } while (k < 64);
}

fn bool? process_scan_header(Jpeg *jpeg, InStream stream) @local
{
    int ls = io::read_be_ushort(stream)!;
    jpeg.scan_n = stream.read_byte()!;
    if (jpeg.scan_n < 1 || jpeg.scan_n > 4 || jpeg.scan_n > (int) jpeg.info.channel)
    {
        return CORRUPT_JPEG~;
    }

    if (ls != 6 + 2 * jpeg.scan_n) return BAD_SOS_LEN~;

    for (int i = 0; i < jpeg.scan_n; i++)
    {
        int id = stream.read_byte()!;
        int q = stream.read_byte()!;

        int which;
        for (which = 0; which < jpeg.info.channel.pixel_sz; which++)
        {
            if (jpeg.img_comp[which].id == id) break;
        }

        if (which == jpeg.info.channel.pixel_sz) return false;

        jpeg.img_comp[which].hd = q >> 4;
        if (jpeg.img_comp[which].hd > 3) return BAD_DC_HUFF~;

        jpeg.img_comp[which].ha = q & 15;
        if (jpeg.img_comp[which].ha > 3) return BAD_AC_HUFF~;

        jpeg.order[i] = which;
    }

    jpeg.spec_start = stream.read_byte()!;
    jpeg.spec_end = stream.read_byte()!;

    int aa = stream.read_byte()!;

    jpeg.succ_high = aa >> 4;
    jpeg.succ_low = aa & 15;

    if (jpeg.progressive) {
        if (jpeg.spec_start > 63 || jpeg.spec_end > 63 || jpeg.spec_start > jpeg.spec_end ||
            jpeg.succ_high > 13 || jpeg.succ_low > 13) return BAD_SOS~;
    } else {
        if (jpeg.spec_start != 0) return BAD_SOS~;
        if (jpeg.succ_high !=0 || jpeg.succ_low != 0) return BAD_SOS~;

        jpeg.spec_end = 63;
    }

    return true;
}

fn void cleanup(Jpeg *jpeg, Allocator alloc) @local @inline => free_components(jpeg, alloc, jpeg.img_n);

fn void? decode_header(Jpeg *jpeg, InStream stream, Allocator alloc, bool test) @local
{
    int m;
    jpeg.jfif = false;
    jpeg.app14_color_transform = -1;
    jpeg.marker = MARKER_NONE;
    m = get_marker(jpeg, stream)!;

    if (!soi(m)) return CORRUPT_JPEG~;
    if (test) return;

    m = get_marker(jpeg, stream)!;
    while (!sof(m))
    {
        if (!process_marker(jpeg, stream, m)!) return CORRUPT_JPEG~;
        m = get_marker(jpeg, stream)!;
        while (m == MARKER_NONE)
        {
            int? m2 = get_marker(jpeg, stream);
            if (catch err = m2)
            {
                if (err == io::EOF) return NO_SOF~;

                err~!;
            }

            m = m2;
        }
    }

    jpeg.progressive = sof_progressive(m);
    process_frame_header(jpeg, stream, alloc)!;
}

fn void? process_frame_header(Jpeg *jpeg, InStream stream, Allocator alloc)
{
    int lf, p, q, c;
    int h_max = 1;
    int v_max = 1;

    lf = io::read_be_ushort(stream)!;
    if (lf < 11) return BAD_SOF_LEN~;
    p = stream.read_byte()!;
    if (p != 8) return image::UNSUPPORTED_DEPTH~;

    jpeg.info.height = io::read_be_ushort(stream)!;
    jpeg.info.width = io::read_be_ushort(stream)!;

    if (jpeg.info.width <= 0 || jpeg.info.height <= 0) return image::INVALID_DIMENSIONS~;
    if (jpeg.info.width > image::MAX_DIMENSIONS || jpeg.info.height > image::MAX_DIMENSIONS)
    {
        return image::DIMENSIONS_TOO_LARGE~;
    }

    c = stream.read_byte()!;
    if (c != 3 && c != 1 && c != 4) return CORRUPT_JPEG~;
    jpeg.img_n = c;
    jpeg.info.channel = (GfxChannel) c;

    for (int i = 0; i < c; i++)
    {
        jpeg.img_comp[i].data = {};
        jpeg.img_comp[i].linebuf = {};
    }

    if (lf != 8 + 3 * c) return BAD_SOF_LEN~;

    jpeg.rgb = 0;
    for (int i = 0; i < c; i++)
    {
        const RGB = "RGB";

        jpeg.img_comp[i].id = stream.read_byte()!;
        if (jpeg.info.channel == RGB && jpeg.img_comp[i].id == RGB[i]) jpeg.rgb++;

        q = stream.read_byte()!;

        jpeg.img_comp[i].h = (q >> 4);
        if (!jpeg.img_comp[i].h || jpeg.img_comp[i].h > 4) return CORRUPT_JPEG~;

        jpeg.img_comp[i].v = q & 15;
        if (!jpeg.img_comp[i].v || jpeg.img_comp[i].v > 4) return CORRUPT_JPEG~;

        jpeg.img_comp[i].tq = stream.read_byte()!;
        if (jpeg.img_comp[i].tq > 3) return CORRUPT_JPEG~;
    }

    sz alloc_size = ((sz) jpeg.info.width).overflow_mul(jpeg.info.height)
        .overflow_mul(jpeg.info.channel.pixel_sz) ?? image::DIMENSIONS_TOO_LARGE~!;

    for (int i = 0; i < c; i++)
    {
        h_max = math::max(h_max, jpeg.img_comp[i].h);
        v_max = math::max(v_max, jpeg.img_comp[i].v);
    }

    for (int i = 0; i < c; i++)
    {
        if (h_max % jpeg.img_comp[i].h != 0) return CORRUPT_JPEG~;
        if (v_max % jpeg.img_comp[i].v != 0) return CORRUPT_JPEG~;
    }

    jpeg.img_h_max = h_max;
    jpeg.img_v_max = v_max;
    jpeg.img_mcu_w = h_max * 8;
    jpeg.img_mcu_h = v_max * 8;

    jpeg.img_mcu_x = (jpeg.info.width + jpeg.img_mcu_w - 1) / jpeg.img_mcu_w;
    jpeg.img_mcu_y = (jpeg.info.height + jpeg.img_mcu_h - 1) / jpeg.img_mcu_h;

    for (int i = 0; i < c; i++)
    {
        jpeg.img_comp[i].x = (jpeg.info.width * jpeg.img_comp[i].h + h_max - 1) / h_max;
        jpeg.img_comp[i].y = (jpeg.info.height * jpeg.img_comp[i].v + v_max - 1) / v_max;

        /*
         * to simplify generation, we'll allocate enough memory to decode
         * the bogus oversized data from using interleaved MCUs and their
         * big blocks (e.g. a 16x16 iMCU on an image of width 33); we won't
         * discard the extra data until colorspace conversion
         *
         * img_mcu_x, img_mcu_y: <=17 bits; comp[i].h and .v are <=4 (checked earlier)
         * so these muls can't overflow with 32-bit ints (which we require)
         */
        jpeg.img_comp[i].w2 = jpeg.img_mcu_x * jpeg.img_comp[i].h * 8;
        jpeg.img_comp[i].h2 = jpeg.img_mcu_y * jpeg.img_comp[i].v * 8;

        jpeg.img_comp[i].coeff = {};
        jpeg.img_comp[i].raw_coeff = {};

        jpeg.img_comp[i].linebuf = {};

        alloc_size = (sz) jpeg.img_comp[i].w2 * jpeg.img_comp[i].h2;

        void*? maybe = alloc::calloc_try(alloc, alloc_size + 15);
        if (catch err = maybe)
        {
            free_components(jpeg, alloc, i + 1);
            err~!;
        }

        jpeg.img_comp[i].raw_data = maybe;

        /* XXX: verify this is okay, or use calloc_aligned + free_aligned */
        jpeg.img_comp[i].data = ((char*) (((uptr) jpeg.img_comp[i].raw_data + 15) & (uptr) ~15))[:alloc_size];

        if (jpeg.progressive)
        {
            jpeg.img_comp[i].coeff_w = jpeg.img_comp[i].w2 / 8;
            jpeg.img_comp[i].coeff_h = jpeg.img_comp[i].h2 / 8;

            alloc_size = (sz) jpeg.img_comp[i].w2 * jpeg.img_comp[i].h2 *
                short::size;

            void*? maybe2 = alloc::calloc_try(alloc, alloc_size + 15);
            if (catch err = maybe2)
            {
                free_components(jpeg, alloc, i + 1);
                err~!;
            }

            jpeg.img_comp[i].raw_coeff = maybe2;
            sz coeff_count = (sz) jpeg.img_comp[i].w2 * jpeg.img_comp[i].h2;
            jpeg.img_comp[i].coeff = ((short*) (((uptr) jpeg.img_comp[i].raw_coeff + 15) & (uptr) ~15))[:coeff_count];
        }
    }
}

fn void free_components(Jpeg *jpeg, Allocator alloc, int ncomp)
{
    for (int i = 0; i < ncomp; i++)
    {
        if (jpeg.img_comp[i].raw_data)
        {
            alloc::free(alloc, jpeg.img_comp[i].raw_data);
            jpeg.img_comp[i].raw_data = null;
            jpeg.img_comp[i].data = {};
        }

        if (jpeg.img_comp[i].raw_coeff)
        {
            alloc::free(alloc, jpeg.img_comp[i].raw_coeff);
            jpeg.img_comp[i].raw_coeff = null;
            jpeg.img_comp[i].coeff = {};
        }

        if (jpeg.img_comp[i].linebuf)
        {
            alloc::free(alloc, jpeg.img_comp[i].linebuf);
            jpeg.img_comp[i].linebuf = {};
        }
    }
}

fn bool? process_marker(Jpeg *jpeg, InStream stream, int m) @local
{
    int l;
    switch (m) {
    case MARKER_NONE:
        return EXPECTED_MARKER~;

    case 0xDD: /* DRI - specify restart interval */
        if (io::read_be_ushort(stream)! != 4) return BAD_DRI_LEN~;
        jpeg.restart_interval = io::read_be_ushort(stream)!;
        return true;

    case 0xDB: /* DQT - define quantization table */
        l = io::read_be_ushort(stream)! - 2;
        while (l > 0)
        {
            int q = stream.read_byte()!;
            int p = q >> 4;
            bool sixteen = p != 0;
            int t = q & 15;
            if (p != 0 && p != 1) return BAD_DQT_TYPE~;
            if (t > 3) return BAD_DQT_TABLE~;

            for (int i = 0; i < 64; i++)
            {
                jpeg.dequant[t][DEZIGZAG[i]] = (ushort) (sixteen ?
                    io::read_be_ushort(stream)! : stream.read_byte()!);
            }

            l -= (sixteen ? 129 : 65);
        }

        return l == 0;
    case 0xC4: /* DHT - define huffman table */
        l = io::read_be_ushort(stream)! - 2;
        while (l > 0)
        {
            char *v;
            int[16] sizes;
            int q = stream.read_byte()!;
            int tc = q >> 4;
            int th = q & 15;
            if (tc > 1 || th > 3) return BAD_DHT_HEADER~;
            
            int n;
            for (int i = 0; i < 16; i++)
            {
                sizes[i] = stream.read_byte()!;
                n += sizes[i];
            }

            if (n > 256) return BAD_DHT_HEADER~;

            l -= 17;

            if (tc == 0) {
                if (!build_huffman(&jpeg.huff_dc[th], &sizes)!) return false;
                v = &jpeg.huff_dc[th].values;
            } else {
                if (!build_huffman(&jpeg.huff_ac[th], &sizes)!) return false;
                v = &jpeg.huff_ac[th].values;
            }

            for (int i = 0; i < n; i++)
            {
                v[i] = stream.read_byte()!;
            }

            if (tc != 0) build_fast_ac(&jpeg.fast_ac[th], &jpeg.huff_ac[th]);

            l -= n;
        }

        return l == 0;
    }

    if ((m >= 0xE0 && m <= 0xEF) || m == 0xFE)
    {
        l = io::read_be_ushort(stream)!;
        if (l < 2)
        {
            return m == 0xFE ? BAD_COM_LEN~ : BAD_APP_LEN~;
        }

        l -= 2;

        if (m == 0xE0 && l >= 5) { /* JFIF APP0 segment */
            bool ok = true;

            foreach (c : "JFIF\0")
            {
                if (stream.read_byte()! != c) ok = false;
            }

            l -= 5;

            if (ok) jpeg.jfif = true;
        } else if (m == 0xEE && l >= 12) { /* Adobe APP14 segment */
            bool ok = true;

            foreach (c : "Adobe\0")
            {
                if (stream.read_byte()! != c) ok = false;
            }

            l -= 6;
            if (ok)
            {
                stream.read_byte()!; /* version */
                io::read_be_ushort(stream)!; /* flags0 */
                io::read_be_ushort(stream)!; /* flags1 */
                jpeg.app14_color_transform = stream.read_byte()!; /* colo transform */

                l -= 6;
            }
        }

        io::skip(stream, l)!;
        return true;
    }

    return CORRUPT_JPEG~;
}

fn void build_fast_ac(short[] fast_ac, Huffman *h)
{
    for (int i = 0; i < (1 << FAST_BITS); i++)
    {
        char fast = h.fast[i];
        fast_ac[i] = 0;

        if (fast < 255)
        {
            int rs = h.values[fast];
            int run = (rs >> 4) & 15;
            int magbits = rs & 15;
            int len = h.size[fast];

            if (magbits && len + magbits <= FAST_BITS)
            {
                int k = ((i << len) & ((1 << FAST_BITS) - 1)) >> (FAST_BITS - magbits);
                int m = 1 << (magbits - 1);

                if (k < m) k += (~0 << magbits) + 1;
                
                if (k >= -128 && k <= 127)
                {
                    fast_ac[i] = (short) ((k * 256) + (run * 16) + (len + magbits));
                }
            }
        }
    }
}

fn bool? build_huffman(Huffman *h, int[] count)
{
    int j, k;
    uint code;

    for (int i = 0; i < 16; i++)
    {
        for (j = 0; j < count[i]; j++)
        {
            h.size[k++] = (char) i + 1;
            if (k >= 257) return BAD_SIZE_LIST~;
        }
    }
    h.size[k] = 0;

    code = 0;
    k = 0;
    for (j = 1; j <= 16; j++)
    {
        h.delta[j] = k - (int) code;
        if (h.size[k] == j)
        {
            while (h.size[k] == j)
            {
                h.code[k++] = (ushort) (code++);
            }

            if (code - 1 >= (1u << j)) return BAD_CODE_LENGTHS~;
        }

        h.maxcode[j] = code << (16 - j);
        code <<= 1;
    }
    h.maxcode[j] = 0xffffffff;

    mem::set(&h.fast, 255, 1 << FAST_BITS);
    for (int i = 0; i < k; i++)
    {
        int s = h.size[i];
        if (s <= FAST_BITS)
        {
            int c = h.code[i] << (FAST_BITS - s);
            int m = 1 << (FAST_BITS - s);
            for (j = 0; j < m; j++)
            {
                h.fast[c + j] = (char) i;
            }
        }
    }

    return true;
}

fn int? get_marker(Jpeg *jpeg, InStream stream) @local
{
    char x;
    if (jpeg.marker != MARKER_NONE)
    {
        x = jpeg.marker;
        jpeg.marker = MARKER_NONE;
        return x;
    }

    x = stream.read_byte()!;
    if (x != 0xFF) return MARKER_NONE;

    while (x == 0xFF) x = stream.read_byte()!;
    return x;
}

fn bool is_jpeg(InStream stream) @local
{
    Jpeg jpeg;
    jpeg.setup();
    if (catch decode_header(&jpeg, stream, null, true)) return false;

    return true;
}

<*
 @require &stream.seek != null : "Stream has to be seekable"
 @require &stream.cursor != null : "Stream has to support position"
*>
fn bool? test(InStream stream)
{
    sz off = stream.cursor()!;
    defer (void) stream.seek(off);

    return is_jpeg(stream);
}

/*
 * given a value that's at position X in the zigzag stream,
 * where does it appear in the 8x8 matrix coded as row-major?
 */
const char[64+15] DEZIGZAG =
{
    0, 1, 8, 16, 9, 2, 3, 10,
    17, 24, 32, 25, 18, 11, 4, 5,
    12, 19, 26, 33, 40, 48, 41, 34,
    27, 20, 13, 6, 7, 14, 21, 28,
    35, 42, 49, 56, 57, 50, 43, 36,
    29, 22, 15, 23, 30, 37, 44, 51,
    58, 59, 52, 45, 38, 31, 39, 46,
    53, 60, 61, 54, 47, 55, 62, 63,
    // let corrupt input sample past end
    63, 63, 63, 63, 63, 63, 63, 63,
    63, 63, 63, 63, 63, 63, 63
};

/* kernels */
fn void Jpeg.setup(&self)
{
    self.idct_block_kernel = &idct_block;
    self.ycbcr_to_rgb_kernel = &ycbcr_to_rgb_row;
    self.resample_row_hv_2_kernel = &resample_row_hv_2;
}

/* macros */
macro int f2f(float x) @local => (int) (((x) * 4096 + 0.5f));
macro int fsh(int x) @local => x * 4096;

struct Idct1d @local {
   int t0,t1,t2,t3,p1,p2,p3,p4,p5,x0,x1,x2,x3;
}

fn Idct1d idct_1d(int s0, int s1, int s2, int s3, int s4, int s5, int s6, int s7)
    @inline @local
{
   int t0,t1,t2,t3,p1,p2,p3,p4,p5,x0,x1,x2,x3;
   p2 = s2;
   p3 = s6;
   p1 = (p2 + p3) * f2f(0.5411961f);
   t2 = p1 + p3 * f2f(-1.847759065f);
   t3 = p1 + p2 * f2f( 0.765366865f);
   p2 = s0;
   p3 = s4;
   t0 = fsh(p2 + p3);
   t1 = fsh(p2 - p3);
   x0 = t0 + t3;
   x3 = t0 - t3;
   x1 = t1 + t2;
   x2 = t1 - t2;
   t0 = s7;
   t1 = s5;
   t2 = s3;
   t3 = s1;
   p3 = t0 + t2;
   p4 = t1 + t3;
   p1 = t0 + t3;
   p2 = t1 + t2;
   p5 = (p3 + p4) * f2f( 1.175875602f);
   t0 = t0 * f2f( 0.298631336f);
   t1 = t1 * f2f( 2.053119869f);
   t2 = t2 * f2f( 3.072711026f);
   t3 = t3 * f2f( 1.501321110f);
   p1 = p5 + p1 * f2f(-0.899976223f);
   p2 = p5 + p2 * f2f(-2.562915447f);
   p3 = p3 * f2f(-1.961570560f);
   p4 = p4 * f2f(-0.390180644f);
   t3 += p1 +p4;
   t2 += p2 +p3;
   t1 += p2 +p4;
   t0 += p1 +p3;

   return { t0, t1, t2, t3, p1, p2, p3, p4, p5, x0, x1, x2, x3 };
}

fn char clamp(int x) @inline @local
{
    if ((uint) x > 255) {
        if (x < 0) return 0;
        if (x > 255) return 255;
    }

    return (char) x;
}

/* scalar */
fn void idct_block(char[] out, int out_stride, short[] data) @local
{
    int[64] val;
    int[] v = &val;
    char[] o;
    short[] d = data;

    for (int i = 0; i < 8; i++, d = d[1..], v = v[1..])
    {
        if (d[8] == 0 && d[16] == 0 && d[24] == 0 && d[32] == 0
            && d[40] == 0 && d[48] == 0 && d[56] == 0) {
            /*
             * no shortcut                 0     seconds
             * (1|2|3|4|5|6|7)==0          0     seconds
             * all separate               -0.047 seconds
             * 1 && 2|3 && 4|5 && 6|7:    -0.047 seconds
            */
            int dcterm = d[0] * 4;
            v[0] = v[8] = v[16] = v[24] = v[32] = v[40] = v[48] = v[56] = dcterm;
        } else {
            Idct1d res = idct_1d(d[0], d[8], d[16], d[24], d[32], d[40], d[48],
                d[56]);

            /*
             * constants scaled things up by 1<<12; let's bring them back
             * down, but keep 2 extra bits of precision
             */
            res.x0 += 512; res.x1 += 512; res.x2 += 512; res.x3 += 512;
            v[0]  = (res.x0 + res.t3) >> 10;
            v[56] = (res.x0 - res.t3) >> 10;
            v[8]  = (res.x1 + res.t2) >> 10;
            v[48] = (res.x1 - res.t2) >> 10;
            v[16] = (res.x2 + res.t1) >> 10;
            v[40] = (res.x2 - res.t1) >> 10;
            v[24] = (res.x3 + res.t0) >> 10;
            v[32] = (res.x3 - res.t0) >> 10;
        }
    }

    for (int i = 0, v = &val; i < 8; i++, v = v[8..])
    {
        o = out[(sz) i * out_stride : 8];

        Idct1d res = idct_1d(v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7]);
        /*
         * constants scaled things up by 1<<12, plus we had 1<<2 from first
         * loop, plus horizontal and vertical each scale by sqrt(8) so together
         * we've got an extra 1<<3, so 1<<17 total we need to remove.
         * so we want to round that, which means adding 0.5 * 1<<17,
         * aka 65536. Also, we'll end up with -128 to 127 that we want
         * to encode as 0..255 by adding 128, so we'll add that before the shift
         */
        res.x0 += 65536 + (128<<17);
        res.x1 += 65536 + (128<<17);
        res.x2 += 65536 + (128<<17);
        res.x3 += 65536 + (128<<17);

        /*
         * tried computing the shifts into temps, or'ing the temps to see
         * if any were out of range, but that was slower
         */
        o[0] = clamp((res.x0 + res.t3) >> 17);
        o[7] = clamp((res.x0 - res.t3) >> 17);
        o[1] = clamp((res.x1 + res.t2) >> 17);
        o[6] = clamp((res.x1 - res.t2) >> 17);
        o[2] = clamp((res.x2 + res.t1) >> 17);
        o[5] = clamp((res.x2 - res.t1) >> 17);
        o[3] = clamp((res.x3 + res.t0) >> 17);
        o[4] = clamp((res.x3 - res.t0) >> 17);
    }
}

macro float2fixed(float x) => ((int) ((x) * 4096.0f + 0.5f)) << 8;

fn void ycbcr_to_rgb_row(char[] out, char *y, char *pcb, char *pcr, int count,
    int step) @local
{
    for (int i = 0; i < count; i++)
    {
        int y_fixed = (y[i] << 20) + (1 << 19);
        int r, g, b;
        int cr = pcr[i] - 128;
        int cb = pcb[i] - 128;

        r = y_fixed + cr * float2fixed(1.40200f);
        g = y_fixed + (cr * -float2fixed(0.71414f)) + (int) (((uint)(cb * -float2fixed(0.34414f))) & 0xffff0000);
        b = y_fixed + cb * float2fixed(1.77200f);

        r >>= 20;
        g >>= 20;
        b >>= 20;

        out[0] = clamp(r);
        out[1] = clamp(g);
        out[2] = clamp(b);
        out[3] = 255;
        out = out[step..];
    }
}

macro div4(x) @local => (char) (x >> 2);
macro div16(x) @local => (char) (x >> 4);

fn char[] resample_row_hv_2(char[] out, char[] in_near, char[] in_far, int w,
    int hs) @local
{
    int t0, t1;
    if (w == 1) {
        out[0] = out[1] = div4(3 * in_near[0] + in_far[0] + 2);
        return out;
    }

    t1 = 3 * in_near[0] + in_far[0];
    out[0] = div4(t1 + 2);
    for (int i = 1; i < w; i++)
    {
        t0 = t1;
        t1 = 3 * in_near[i] + in_far[i];
        out[i * 2 - 1] = div16(3 * t0 + t1 + 8);
        out[i * 2] = div16(3 * t1 + t0 + 8);
    }

    out[w * 2 - 1] = div4(t1 + 2);
    return out;
}
