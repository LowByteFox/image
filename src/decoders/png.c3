/* SPDX-License-Identifier: ISC */
module std::gfx::image::png;

import std::io, std::bits, std::hash::crc32, std::hash::adler32, std::math;
import std::compression::deflate;
import std::gfx::image @public;

excuse {
    NOT_PNG,
    MULTIPLE_IHDR,
    BAD_IHDR_LEN,
    CORRUPT_PNG,
    UNSUPPORTED_FILTER,
    BAD_INTERLACE_METHOD,
    INVALID_PLTE,
    IDAT_TOO_LARGE,
    IDAT_LARGE_DATA,
    UNKNOWN_PNG_CHUNK,

    TRUNCATED_ZLIB_STREAM,
    INVALID_ZLIB_HEADER,
    UNSUPPORTED_ZLIB_DICT
}

fn Image? decode(Allocator alloc, char[] data) @inline
    => load(alloc, &&io::wrap_bytes(data));

fn Image? read(Allocator alloc, String filename) @inline
{
    File file = file::open(filename, "rb")!;
    defer (void) file.close();

    return load(alloc, &file);
}

fn Image? load(Allocator alloc, InStream stream) @private
{
    Image image;
    Png png = {
        .info = &image.info,
        .stream = stream,
    };

    image.depth = U8;
    parse(&png, alloc)!;

    image.data = png.out;
    image.type = PNG;
    return image;
}

/* utils */
struct Png @local {
    Info *info;
    InStream stream;
    char[] idata, expanded, out;
    int depth;
    bool is_iphone;
}

struct PngChunk @local {
    uint len, type;
}

const char[9] DEPTH_SCALE_TABLE = {
    0, 0xff, 0x55, 0, 0x11, 0, 0, 0, 0x01
};

fn void? parse(Png *png, Allocator alloc) @local
{
    char[1024] palette;
    char pal_img_n;
    bool has_trans;
    char[3] tc;
    ushort[3] tc16;
    uint ioff, idata_limit, pal_len;
    bool first = true;
    int interlace, color;

    if (!check_header(png.stream)) return NOT_PNG~;

    defer catch if (png.idata) alloc::free(alloc, png.idata);
    defer catch if (png.expanded) alloc::free(alloc, png.expanded);
    defer catch if (png.out) alloc::free(alloc, png.out);

    for (;;)
    {
        PngChunk chunk;
        chunk.len = io::read_be_uint(png.stream)!;
        InStream original_stream = png.stream;

        CrcStream crc;
        crc.init(png.stream);

        png.stream = &crc;
        defer png.stream = original_stream;

        chunk.type = io::read_be_uint(png.stream)!;

        switch (chunk.type) {
        case png_type('C', 'g', 'B', 'I'):
            if (!first) return MULTIPLE_IHDR~;

            png.is_iphone = true;
            png.info.is_iphone_png = true;
            image::fast_skip(png.stream, chunk.len)!;
        case png_type('I', 'H', 'D', 'R'):
            int comp, filter;

            if (!first) return MULTIPLE_IHDR~;
            first = false;

            if (chunk.len != 13) return BAD_IHDR_LEN~;

            png.info.width = io::read_be_int(png.stream)!;
            png.info.height = io::read_be_int(png.stream)!;

            if (png.info.width > image::MAX_DIMENSIONS ||
                png.info.height > image::MAX_DIMENSIONS) return image::DIMENSIONS_TOO_LARGE~;

            png.depth = png.stream.read_byte()!;
            switch (png.depth) {
            case 1: case 2: case 4: case 8: case 16:
                break;
            default:
                return image::UNSUPPORTED_DEPTH~;
            }

            color = png.stream.read_byte()!;
            if (color > 6) return CORRUPT_PNG~;
            if (color == 3 && png.depth == 16) return CORRUPT_PNG~;

            if (color == 3) {
                pal_img_n = 3;
            } else if (color & 1) {
                return CORRUPT_PNG~;
            }

            if (png.depth < 8 && color != 0 && color != 3) return CORRUPT_PNG~;
            
            comp = png.stream.read_byte()!;
            if (comp) return image::UNSUPPORTED_COMPRESSION~;
            
            filter = png.stream.read_byte()!;
            if (filter) return UNSUPPORTED_FILTER~;

            interlace = png.stream.read_byte()!;
            if (interlace > 1) return BAD_INTERLACE_METHOD~;

            if (png.info.width <= 0 || png.info.height <= 0) return image::INVALID_DIMENSIONS~;

            if (!pal_img_n) {
                png.info.channel = (Channel) ((color & 2 ? 3 : 1) + (color & 4 ? 1 : 0));
                if ((1 << 30) / png.info.width / png.info.channel.pixel_sz <
                    png.info.height) return image::DIMENSIONS_TOO_LARGE~;
            } else {
                png.info.channel = GRAY;

                if ((1 << 30) / png.info.width / 4 < png.info.height) return image::DIMENSIONS_TOO_LARGE~;
            }
        case png_type('P', 'L', 'T', 'E'):
            if (first) return CORRUPT_PNG~;
            if (png.idata) return CORRUPT_PNG~;
            if (chunk.len == 0 || chunk.len > 256 * 3) return INVALID_PLTE~;

            pal_len = chunk.len / 3;

            /* Why does stb_image have this?
             * now that I think about it, int / int will "perform" floor():
             * pl = 5 / 3   -> 1
             * pl * 3 != 5  -> true
             */
            if (pal_len * 3 != chunk.len) return INVALID_PLTE~;

            for (uint i = 0; i < pal_len; i++)
            {
                palette[i * 4 + 0] = png.stream.read_byte()!;
                palette[i * 4 + 1] = png.stream.read_byte()!;
                palette[i * 4 + 2] = png.stream.read_byte()!;
                palette[i * 4 + 3] = 0xFF;
            }
        case png_type('t', 'R', 'N', 'S'):
            if (first) return CORRUPT_PNG~;
            if (png.idata) return CORRUPT_PNG~;
            if (pal_img_n) {
                if (!pal_len) return CORRUPT_PNG~;
                if (chunk.len > pal_len) return CORRUPT_PNG~;
                pal_img_n = 4;

                for (uint i = 0; i < chunk.len; i++)
                {
                    palette[i * 4 + 3] = png.stream.read_byte()!;
                }
            } else {
                if (!(png.info.channel.ordinal & 1)) return CORRUPT_PNG~;
                if (chunk.len != (uint) (png.info.channel.ordinal * 2)) return CORRUPT_PNG~;

                has_trans = true;

                if (png.depth == 16) {
                    for (int k = 0; k < png.info.channel.ordinal && k < 3; k++)
                    {
                        tc16[k] = io::read_be_ushort(png.stream)!;
                    }
                } else {
                    for (int k = 0; k < png.info.channel.ordinal && k < 3; k++)
                    {
                        tc[k] = ((char) (io::read_be_ushort(png.stream)! & 255)) *
                            DEPTH_SCALE_TABLE[png.depth];
                    }
                }
            }
        case png_type('I', 'D', 'A', 'T'):
            if (first) return CORRUPT_PNG~;
            if (pal_img_n && !pal_len) return CORRUPT_PNG~;

            if (chunk.len > (1u << 30)) return IDAT_TOO_LARGE~;
            /* stb returns 0, not really sure what to do? */
            if (catch ioff.overflow_add(chunk.len)) return CORRUPT_PNG~;

            if (ioff + chunk.len > idata_limit)
            {
                if (idata_limit == 0) idata_limit = chunk.len > 4096 ? chunk.len : 4096;

                while (ioff + chunk.len > idata_limit)
                {
                    if (idata_limit > (int::max / 2)) return IDAT_LARGE_DATA~;
                    idata_limit *= 2;
                }

                png.idata = alloc::realloc_array_try(alloc, png.idata, char, idata_limit)!;
            }

            io::read_all(png.stream, png.idata[ioff:chunk.len])!;
            ioff += chunk.len;
        case png_type('I', 'E', 'N', 'D'):
            uint raw_len, bpl;

            if (first) return CORRUPT_PNG~;
            if (chunk.len != 0) return CORRUPT_PNG~;
            if (!png.idata) return CORRUPT_PNG~;

            bpl = ((uint) png.info.width * (uint) png.depth + 7) / 8;
            raw_len = bpl * (uint) png.info.height * (uint) png.info.channel.pixel_sz +
                (uint) png.info.height;

            /* zlib? deflate */
            png.expanded = decode_zlib_guesssize(alloc, png.idata[:ioff],
                raw_len, !png.is_iphone)!;
            raw_len = png.expanded.len;

            alloc::free(alloc, png.idata);
            png.idata = {};

            create_png_image(png, alloc, raw_len, color, interlace)!;
            if (has_trans)
            {
                png.info.channel++;
                if (png.depth == 16) {
                    compute_transparency16(png, alloc, tc16)!;
                } else {
                    compute_transparency(png, alloc, tc)!;
                }
            }
            if (png.is_iphone && png.info.channel > GRAY_ALPHA && png.info.depth != U16) de_iphone(png);

            if (pal_img_n) {
                png.info.channel = (Channel) pal_img_n;

                expand_png_palette(png, alloc, &palette, pal_len)!;
            }

            alloc::free(alloc, png.expanded);
            png.expanded = {};
            if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
            return;
        default:
            if (first) return CORRUPT_PNG~;
            if ((chunk.type & (1u << 29)) == 0) return UNKNOWN_PNG_CHUNK~;
            image::fast_skip(png.stream, chunk.len)!;
            break;
        }

        if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
    }
}

fn void de_iphone(Png *png) @local
{
    uint pixel_count = (uint) png.info.width * (uint) png.info.height;
    char *p = png.out;

    if (png.info.channel == RGB) {
        for (uint i = 0; i < pixel_count; i++)
        {
            @swap(p[0], p[2]);
            p += 3;
        }
    } else {
        assert(png.info.channel == RGBA);

        for (uint i = 0; i < pixel_count; i++)
        {
            uint a = p[3];
            uint t = p[0];

            if (a) {
                uint half = a / 2;
                p[0] = (char) math::min((((uint) p[2] * 255 + half) / a), 255u);
                p[1] = (char) math::min((((uint) p[1] * 255 + half) / a), 255u);
                p[2] = (char) math::min(((t * 255 + half) / a), 255u);
            } else {
                p[0] = p[2];
                p[2] = (char) t;
            }

            p += 4;
        }
    }
}

fn void? compute_transparency(Png *png, Allocator alloc, char[3] tc) @local
{
    sz pixel_count = (sz) png.info.width * png.info.height;
    char[] expanded = alloc::new_array_try(alloc, char, pixel_count * png.info.channel.pixel_sz)!;
    char *src = png.out.ptr;
    char *dst = expanded.ptr;

    assert(png.info.channel == GRAY_ALPHA || png.info.channel == RGBA);

    if (png.info.channel == GRAY_ALPHA) {
        for (sz i = 0; i < pixel_count; i++)
        {
            dst[0] = src[0];
            dst[1] = (src[0] == tc[0]) ? 0 : 255;
            src += 1;
            dst += 2;
        }
    } else {
        for (sz i = 0; i < pixel_count; i++)
        {
            dst[0] = src[0];
            dst[1] = src[1];
            dst[2] = src[2];
            dst[3] = (src[0] == tc[0] && src[1] == tc[1] && src[2] == tc[2]) ? 0 : 255;
            src += 3;
            dst += 4;
        }
    }

    alloc::free(alloc, png.out);
    png.out = expanded;
}

fn void? compute_transparency16(Png *png, Allocator alloc, ushort[3] tc) @local
{
    sz pixel_count = (sz) png.info.width * png.info.height;
    char[] expanded = alloc::new_array_try(alloc, char, pixel_count * png.info.channel.pixel_sz * 2)!;
    ushort *src = (ushort*) png.out.ptr;
    ushort *dst = (ushort*) expanded.ptr;

    assert(png.info.channel == GRAY_ALPHA || png.info.channel == RGBA);

    if (png.info.channel == GRAY_ALPHA) {
        for (sz i = 0; i < pixel_count; i++)
        {
            dst[0] = src[0];
            dst[1] = (src[0] == tc[0]) ? 0 : 65535;
            src += 1;
            dst += 2;
        }
    } else {
        for (sz i = 0; i < pixel_count; i++)
        {
            dst[0] = src[0];
            dst[1] = src[1];
            dst[2] = src[2];
            dst[3] = (src[0] == tc[0] && src[1] == tc[1] && src[2] == tc[2]) ? 0 : 65535;
            src += 3;
            dst += 4;
        }
    }

    alloc::free(alloc, png.out);
    png.out = expanded;
}

fn void? expand_png_palette(Png *png, Allocator alloc, char *palette, uint len) @local
{
    uint pixel_count = (uint) png.info.width * (uint) png.info.height;
    char *p;
    char[] p2, temp_out, orig;
    
    orig = png.out;
    p2 = alloc::new_array_try(alloc, char, (sz) pixel_count * (uint) png.info.channel.pixel_sz)!;
    defer catch alloc::free(alloc, p2);
    p = p2.ptr;
    temp_out = p2;

    if (png.info.channel == RGB) {
        for (uint i = 0; i < pixel_count; i++)
        {
            if (orig[i] >= len) return CORRUPT_PNG~;
            int n = (int) orig[i] * 4;
            p[0] = palette[n];
            p[1] = palette[n + 1];
            p[2] = palette[n + 2];
            p += 3;
        }
    } else {
        for (uint i = 0; i < pixel_count; i++)
        {
            if (orig[i] >= len) return CORRUPT_PNG~;
            int n = (int) orig[i] * 4;
            p[0] = palette[n];
            p[1] = palette[n + 1];
            p[2] = palette[n + 2];
            p[3] = palette[n + 3];
            p += 4;
        }
    }

    alloc::free(alloc, png.out);
    png.out = temp_out;
}

constset Filter : char {
    NONE = 0,
    SUB = 1,
    UP = 2,
    AVG = 3,
    PAETH = 4,
    AVG_FIRST
}

const Filter[5] FIRST_ROW_FILTER = { NONE, SUB, NONE, AVG_FIRST, SUB };

fn void? create_png_image_raw(Png *png, Allocator alloc, char[] data, int x, int y, int color) @local
{
    int bytes = (png.depth == 16 ? 2 : 1);
    uint stride = (uint) x * (uint) png.info.channel.pixel_sz * (uint) bytes;
    uint img_len, img_width_bytes;
    char[] filter_buf;
    bool all_ok = true;
    Channel channel = png.info.channel;

    int output_bytes = channel.pixel_sz * bytes;
    int filter_bytes = channel.pixel_sz * bytes;

    int width = x;
    int height = y;

    sz total_alloc = ((sz) width).overflow_mul(height)
        .overflow_mul(output_bytes) ?? image::DIMENSIONS_TOO_LARGE~!;
    png.out = alloc::new_array_try(alloc, char, total_alloc)!;

    /* TODO: sanity checks */
    img_width_bytes = ((uint) channel.pixel_sz * (uint) width * (uint) png.depth + 7) >> 3;
    img_len = (img_width_bytes + 1) * (uint) height;

    if (data.len < img_len) return CORRUPT_PNG~;

    @pool()
    {
        filter_buf = alloc::new_array_try(tmem, char, (sz) img_width_bytes * 2)!;

        if (png.depth < 8)
        {
            filter_bytes = 1;
            width = (int) img_width_bytes;
        }

        for (uint j = 0; j < (uint) height; j++)
        {
            char *cur = filter_buf.ptr + (j & 1) * img_width_bytes;
            char *prior = filter_buf.ptr + (~j & 1) * img_width_bytes;
            char *dest = png.out.ptr + stride * j;

            int nk = width * filter_bytes;
            Filter filter = (Filter) data[0];
            data = data[1..];

            if ((int) filter > 4)
            {
                all_ok = false;
                break;
            }

            if (j == 0) filter = FIRST_ROW_FILTER[(int) filter];

            switch (filter) {
            case NONE:
                mem::copy(cur, data.ptr, nk);
            case SUB:
                mem::copy(cur, data.ptr, filter_bytes);
                for (int k = filter_bytes; k < nk; k++)
                {
                    cur[k] = (char) ((data[k] + cur[k - filter_bytes]) & 0xFF);
                }
            case UP:
                for (int k = 0; k < nk; k++)
                {
                    cur[k] = (char) ((data[k] + prior[k]) & 0xFF);
                }
            case AVG:
                for (int k = 0; k < filter_bytes; k++)
                {
                    cur[k] = (char) ((data[k] + (prior[k] >> 1)) & 0xFF);
                }
                for (int k = filter_bytes; k < nk; k++)
                {
                    cur[k] = (char) ((data[k] + ((prior[k] + cur[k - filter_bytes]) >> 1)) & 0xFF);
                }
            case PAETH:
                for (int k = 0; k < filter_bytes; k++)
                {
                    cur[k] = (char) ((data[k] + prior[k]) & 0xFF);
                }
                for (int k = filter_bytes; k < nk; k++)
                {
                    cur[k] = (char) ((data[k] + paeth(cur[k - filter_bytes], prior[k], prior[k - filter_bytes])) & 0xFF);
                }
            case AVG_FIRST:
                mem::copy(cur, data.ptr, filter_bytes);
                for (int k = filter_bytes; k < nk; k++)
                {
                    cur[k] = (char) ((data[k] + (cur[k - filter_bytes] >> 1)) & 0xFF);
                }
            }

            data = data[nk..];

            if (png.depth < 8) {
                char scale = (color == 0) ? DEPTH_SCALE_TABLE[png.depth] : 1;
                char *in = cur;
                char *out = dest;
                char inb;
                uint nsmp = (uint) x * (uint) channel.pixel_sz;

                switch (png.depth) {
                case 4:
                    for (uint i = 0; i < nsmp; i++)
                    {
                        if ((i & 1) == 0) inb = *in++;
                        *out++ = scale * (inb >> 4);
                        inb <<= 4;
                    }
                case 2:
                    for (uint i = 0; i < nsmp; i++)
                    {
                        if ((i & 3) == 0) inb = *in++;
                        *out++ = scale * (inb >> 6);
                        inb <<= 2;
                    }
                case 1:
                    for (uint i = 0; i < nsmp; i++)
                    {
                        if ((i & 7) == 0) inb = *in++;
                        *out++ = scale * (inb >> 7);
                        inb <<= 1;
                    }
                default: return image::UNSUPPORTED_DEPTH~;
                }
            } else if (png.depth == 8) {
                mem::copy(dest, cur, (sz) x * channel.pixel_sz);
            } else if (png.depth == 16) {
                png.info.depth = U16;
                ushort *dest16 = (ushort*) dest;
                uint nsmp = (uint) x * (uint) channel.pixel_sz;

                for (uint i = 0; i < nsmp; i++, dest16++, cur += 2)
                {
                    *dest16 = ((ushort) cur[0] << 8) | (ushort) cur[1];
                }
            }
        }
    };
    
    if (!all_ok) return CORRUPT_PNG~;
}

fn int paeth(int a, int b, int c) @local
{
   /* 
    * This formulation looks very different from the reference in the PNG spec, but is
    * actually equivalent and has favorable data dependencies and admits straightforward
    * generation of branch-free code, which helps performance significantly.
    */
   int thresh = c*3 - (a + b);
   int lo = a < b ? a : b;
   int hi = a < b ? b : a;
   int t0 = (hi <= thresh) ? lo : c;
   int t1 = (thresh <= lo) ? hi : t0;
   return t1;
}

fn void? create_png_image(Png *png, Allocator alloc, uint raw_len, int color,
    int interlace) @local
{
    int bytes = (png.depth == 16 ? 2 : 1);
    int out_bytes = png.info.channel.pixel_sz * bytes;

    if (!interlace)
    {
        return create_png_image_raw(png, alloc, png.expanded[:raw_len],
            png.info.width, png.info.height, color);
    }

    char[] data = png.expanded;

    sz final_size = ((sz) png.info.width).overflow_mul(png.info.height)
        .overflow_mul(out_bytes) ?? image::DIMENSIONS_TOO_LARGE~!;

    char[] final = alloc::new_array_try(alloc, char, final_size)!;
    defer catch alloc::free(alloc, final);

    for (int p = 0; p < 7; p++)
    {
        int[] xorig = { 0,4,0,2,0,1,0 };
        int[] yorig = { 0,0,4,0,2,0,1 };
        int[] xspc = { 8,8,4,4,2,2,1 };
        int[] yspc = { 8,8,8,4,4,2,2 };

        int w = (png.info.width - xorig[p] + xspc[p] - 1) / xspc[p];
        int h = (png.info.height - yorig[p] + yspc[p] - 1) / yspc[p];

        if (w && h)
        {
            uint img_len = (((((uint) png.info.channel.pixel_sz * (uint) w * (uint) png.depth) + 7) >> 3) + 1) * (uint) h;
            create_png_image_raw(png, alloc, data, w, h, color)!;

            for (int j = 0; j < h; j++)
            {
                for (int i = 0; i < w; i++)
                {
                    sz out_y = (sz) j * yspc[p] + yorig[p];
                    sz out_x = (sz) i * xspc[p] + xorig[p];
                    mem::copy(final.ptr + out_y * png.info.width * out_bytes + out_x * out_bytes,
                        png.out.ptr + (j * w + i) * out_bytes, out_bytes);
                }
            }

            alloc::free(alloc, png.out);
            png.out = {};
            data = data[img_len..];
        }
    }

    png.out = final;
}

fn char[]? decode_zlib_guesssize(Allocator alloc, char[] input, sz guess_size,
    bool parse_header) @local
{
    char[] raw = input;
    sz trailer_start;

    if (parse_header)
    {
        if (input.len < 7) return TRUNCATED_ZLIB_STREAM~;

        uint cmf = input[0];
        uint flg = input[1];

        if (((cmf << 8) | flg) % 31 != 0) return INVALID_ZLIB_HEADER~;

        if ((cmf & 0x0F) != 8) return INVALID_ZLIB_HEADER~;
        if ((cmf >> 4) > 7) return INVALID_ZLIB_HEADER~;

        if ((flg & 0x20) != 0) return UNSUPPORTED_ZLIB_DICT~;

        trailer_start = input.len - 4;

        raw = input[2 .. trailer_start - 1];
    }

    char[] expanded = deflate::decompress(alloc, raw)!;

    if (parse_header)
    {
        defer catch alloc::free(alloc, expanded);

        uint expected = ((uint) input[trailer_start] << 24)
            | ((uint) input[trailer_start + 1] << 16)
            | ((uint) input[trailer_start + 2] << 8)
            | (uint) input[trailer_start + 3];
        if (adler32::hash(expanded) != expected) return image::CHECKSUM_FAILED~;
    }

    return expanded;
}

macro uint png_type(uint a, uint b, uint c, uint d) =>
    ((a) << 24) + ((b) << 16) + ((c) << 8) + (d);

const char[] SIGNATURE = { 137, 80, 78, 71, 13, 10, 26, 10 };

fn bool? test_png(InStream stream)
{
    sz off = stream.cursor()!;
    defer (void) stream.seek(off);

    return check_header(stream);
}

fn bool check_header(InStream stream) @local
{
    for (int i = 0; i < 8; i++)
    {
        if ((stream.read_byte() ?? 0) != SIGNATURE[i]) return false;
    }

    return true;
}

struct CrcStream (InStream) @local {
    InStream inner;
    Crc32 crc;
}

fn void CrcStream.init(&self, InStream wrapped) @inline
{
    self.crc.init();
    self.inner = wrapped;
}

fn sz? CrcStream.read(&self, char[] buf) @dynamic
{
    sz n = self.inner.read(buf)!;
    self.crc.update(buf[:n]);
    return n;
}

fn char? CrcStream.read_byte(&self) @dynamic
{
    char b = self.inner.read_byte()!;
    self.crc.update_byte(b);
    return b;
}

fn bool CrcStream.check(&self, uint sum) @inline => self.crc.final() == sum;
