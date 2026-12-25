/* SPDX-License-Identifier: ISC */
module std::gfx::image::bmp;

import std::io, std::math, std::bits;
import std::gfx::image @public;

excuse {
    NOT_BMP,
    UNKNOWN_HEADER_VERSION,
    UNSUPPORTED_RLE,
}

fn Image? decode(Allocator alloc, char[] data) @inline
{
    ByteReader stream @noinit;
    stream.init(data);

    return load(alloc, &stream);
}

fn Image? read(Allocator alloc, String filename) @inline
{
    File file = file::open(filename, "rb")!;
    defer (void) file.close();

    return load(alloc, &file);
}

fn Image? load(Allocator alloc, InStream stream) @private
{
    Image image;
    Data info @noinit;
    char[<4>][256] pal;

    int psize;
    uint mr, mg, mb, ma;
    int read_so_far;

    if (catch why = parse_header(stream, &info, &image)) return why~;

    switch {
    case !image.height || image.width <= 0: return image::INVALID_DIMENSIONS~;
    case image.height > image::MAX_DIMENSIONS || image.height < -image::MAX_DIMENSIONS ||
        image.width > image::MAX_DIMENSIONS: return image::DIMENSIONS_TOO_LARGE~;
    }

    bool flip_vertically = image.height > 0;
    image.height = math::abs(image.height);

    mr = info.mr;
    mg = info.mg;
    mb = info.mb;
    ma = info.ma;

    read_so_far = info.hsz + info.extra_read;
    if (info.offset < read_so_far) return image::CORRUPT_DATA~;

    if (info.hsz == 12) {
        if (info.bpp < 16) psize = (info.offset - read_so_far) / 3;
    } else {
        if (info.bpp < 16) psize = (info.offset - read_so_far) >> 2;
    }

    if (!psize)
    {
        int header_limit = 1024;
        int extra_data_limit = 256 * 4;

        switch {
        case read_so_far <= 0 || read_so_far > header_limit:
            return image::CORRUPT_DATA~;
        case info.offset < read_so_far || info.offset - read_so_far > extra_data_limit:
            return image::CORRUPT_DATA~;
        default:
            io::skip(stream, (sz) info.offset - read_so_far)!;
        }
    }

    if (info.bpp == 24 && ma == 0xff000000) {
        image.channel = RGB;
    } else {
        image.channel = ma ? RGBA : RGB;
    }

    sz out_len = ((sz) image.width).overflow_mul(image.height)
        .overflow_mul(image.channel.pixel_sz) ?? image::DIMENSIONS_TOO_LARGE~!;
    char[] out = alloc::new_array_try(alloc, char, out_len)!;
    defer catch alloc::free(alloc, out);

    if (info.bpp < 16) {
        if (psize == 0 || psize > 256) return image::INVALID_PALETTE~;

        for (int i = 0; i < psize; i++)
        {
            pal[i][2] = stream.read_byte()!;
            pal[i][1] = stream.read_byte()!;
            pal[i][0] = stream.read_byte()!;
            if (info.hsz != 12) stream.read_byte()!;
            pal[i][3] = 255;
        }

        io::skip(stream, (sz) info.offset - info.extra_read - info.hsz - (sz) psize * (info.hsz == 12 ? 3 : 4))!;
        int width, pad;
        sz z;

        switch {
        case info.bpp == 1: width = (image.width + 7) >> 3;
        case info.bpp == 4: width = (image.width + 1) >> 1;
        case info.bpp == 8: width = image.width;
        default:
            return image::UNSUPPORTED_DEPTH~;
        }

        pad = (-width) & 3;
        if (info.bpp == 1) {
            for (int j = 0; j < image.height; j++)
            {
                int bit_offset = 7;
                int v = stream.read_byte()!;

                for (int i = 0; i < image.width; i++)
                {
                    int color = (v >> bit_offset) & 0x1;
                    out[z++] = pal[color][0];
                    out[z++] = pal[color][1];
                    out[z++] = pal[color][2];
                    if (image.channel == RGBA) out[z++] = 255;
                    if (i + 1 == image.width) break;
                    if ((--bit_offset) < 0) {
                        bit_offset = 7;
                        v = stream.read_byte()!;
                    }
                }

                io::skip(stream, pad)!;
            }
        } else {
            for (int j = 0; j < image.height; j++)
            {
                for (int i = 0; i < image.width; i += 2)
                {
                    int v = stream.read_byte()!;
                    int v2 = 0;
                    if (info.bpp == 4)
                    {
                        v2 = v & 15;
                        v >>= 4;
                    }
                    out[z++] = pal[v][0];
                    out[z++] = pal[v][1];
                    out[z++] = pal[v][2];
                    if (image.channel == RGBA) out[z++] = 255;
                    if (i + 1 == image.width) break;
                    v = info.bpp == 8 ? stream.read_byte()! : v2;
                    out[z++] = pal[v][0];
                    out[z++] = pal[v][1];
                    out[z++] = pal[v][2];
                    if (image.channel == RGBA) out[z++] = 255;
                }
                
                io::skip(stream, pad)!;
            }
        }
    } else {
        int rshift, gshift, bshift, ashift, rcount, gcount, bcount, acount;
        sz z;
        int easy, width, pad;
        char alpha_override;

        switch (info.bpp) {
        case 24: width = 3 * image.width;
        case 16: width = 2 * image.width;
        case 32: width = 0;
        default: return image::UNSUPPORTED_DEPTH~;
        }
        if (info.hsz == 12 && info.bpp != 24) return image::UNSUPPORTED_DEPTH~;

        pad = (-width) & 3;

        if (info.bpp == 24) {
            easy = 1;
        } else if (info.bpp == 32) {
            if (info.hsz < 56) ma = 0;

            if (mb == 0xff && mg == 0xff00 && mr == 0xff0000 &&
                (ma == 0xff000000 || ma == 0)) 
            {
                easy = 2;
                alpha_override = ma ? 0 : 255;
            }
        }

        if (!easy) {
            if (!mr || !mg || !mb) return image::INVALID_MASK~;

            rshift = 24 - mr.clz(); rcount = mr.popcount();
            gshift = 24 - mg.clz(); gcount = mg.popcount();
            bshift = 24 - mb.clz(); bcount = mb.popcount();
            ashift = 24 - ma.clz(); acount = ma.popcount();

            if (rcount > 8 || gcount > 8 || bcount > 8 || acount > 8) return image::INVALID_MASK~;
        }

        for (int j = 0; j < image.height; j++)
        {
            if (easy) {
                for (int i = 0; i < image.width; i++)
                {
                    char a;
                    out[z + 2] = stream.read_byte()!;
                    out[z + 1] = stream.read_byte()!;
                    out[z + 0] = stream.read_byte()!;
                    z += 3;
                    a = easy == 2 ? (stream.read_byte()! | alpha_override) : 255;
                    if (image.channel == RGBA) out[z++] = a;
                }
            } else {
                int bpp = info.bpp;

                for (int i = 0; i < image.width; i++)
                {
                    uint v = bpp == 16 ? io::read_le_ushort(stream)! : io::read_le_uint(stream)!;
                    uint a;

                    out[z++] = (char) (shiftsigned(v & mr, rshift, rcount) & 0xff);
                    out[z++] = (char) (shiftsigned(v & mg, gshift, gcount) & 0xff);
                    out[z++] = (char) (shiftsigned(v & mb, bshift, bcount) & 0xff);
                    a = ma ? (char) (shiftsigned(v & ma, ashift, acount) &  0xff) : 255;
                    if (image.channel == RGBA) out[z++] = (char) a & 0xff;
                }
            }

            io::skip(stream, pad)!;
        }
    }

    image.raw = out;

    if (flip_vertically) image::vertical_flip(&image);

    image.type = BMP;
    return image;
}


/* Utils */
fn bool is_bmp(InStream stream) @local
{
    if ((stream.read_byte() ?? 0) != 'B') return false;
    if ((stream.read_byte() ?? 0) != 'M') return false;

    (void) io::read_le_int(stream); /* discard filesize */
    (void) io::read_le_short(stream); /* discard reserved */
    (void) io::read_le_short(stream); /* discard reserved */
    (void) io::read_le_int(stream); /* discard data offset */

    uint size = io::read_le_uint(stream) ?? 0;
    return size == 12 || size == 40 || size == 56 || size == 108 || size == 124;
}

fn bool? test_bmp(InStream stream)
{
    sz off = stream.cursor()!;
    /* XXX: maybe actually check this? */
    defer (void) stream.seek(off);

    return is_bmp(stream);
}

struct Data @local {
    int bpp, offset, hsz;
    uint mr, mg, mb, ma;
    int extra_read;
}

fn void? parse_header(InStream stream, Data *info, Image *img) @local
{
    int hsz;

    if ((stream.read_byte() ?? 0) != 'B') return NOT_BMP~;
    if ((stream.read_byte() ?? 0) != 'M') return NOT_BMP~;

    io::read_le_int(stream)!; /* discard filesize */
    io::read_le_short(stream)!; /* discard reserved */
    io::read_le_short(stream)!; /* discard reserved */

    info.offset = io::read_le_int(stream)!;
    info.hsz = hsz = io::read_le_int(stream)!;
    info.mr = info.mg = info.mb = info.ma = 0;
    info.extra_read = 14;

    if (info.offset < 0) return image::INVALID_HEADER~;

    if (hsz != 12 && hsz != 40 && hsz != 56 && hsz != 108 && hsz != 124) return UNKNOWN_HEADER_VERSION~;

    if (hsz == 12) {
        img.width = io::read_le_ushort(stream)!;
        img.height = io::read_le_ushort(stream)!;
    } else {
        img.width = io::read_le_int(stream)!;
        img.height = io::read_le_int(stream)!;
    }

    if ((io::read_le_short(stream) ?? 0) != 1) return image::CORRUPT_DATA~;

    info.bpp = io::read_le_ushort(stream)!;
    if (hsz == 12) return;

    int compress = io::read_le_int(stream)!;
    switch (compress) {
    case 0: break;
    case 1:
    case 2:
        return UNSUPPORTED_RLE~;
    case 3:
        if (info.bpp != 16 && info.bpp != 32) return image::UNSUPPORTED_COMPRESSION~;
    default:
        return image::UNSUPPORTED_COMPRESSION~;
    }

    io::read_le_int(stream)!; /* discard sizeof */
    io::read_le_int(stream)!; /* discard hres */
    io::read_le_int(stream)!; /* discard vres */
    io::read_le_int(stream)!; /* discard colorsused */
    io::read_le_int(stream)!; /* discard max important */

    if (hsz == 40) {
        if (info.bpp == 16 || info.bpp == 32)
        {
            switch (compress) {
            case 0:
                set_mask_defaults(info, compress);
            case 3:
                info.mr = io::read_le_uint(stream)!;
                info.mg = io::read_le_uint(stream)!;
                info.mb = io::read_le_uint(stream)!;
                info.extra_read += 12;

                /* not documented, but generated by photoshop and handled by mspaint */
                if (info.mr == info.mg && info.mg == info.mb) return image::INVALID_MASK~;
            default:
                return image::UNSUPPORTED_COMPRESSION~;
            }
        }
    } else {
        /* V3/V4/V5 */
        if (hsz != 56 && hsz != 108 && hsz != 124) return image::CORRUPT_DATA~;

        info.mr = io::read_le_uint(stream)!;
        info.mg = io::read_le_uint(stream)!;
        info.mb = io::read_le_uint(stream)!;
        info.ma = io::read_le_uint(stream)!;

        if (compress != 3) set_mask_defaults(info, compress);

        if (hsz >= 108)
        {
            io::read_le_int(stream)!; /* discard color space */
            
            for (int i = 0; i < 12; i++)
            {
                io::read_le_int(stream)!; /* discard color space */
            }
        }

        if (hsz == 124)
        {
            io::read_le_int(stream)!; /* discard rendering intent */
            io::read_le_int(stream)!; /* discard offset of profile data */
            io::read_le_int(stream)!; /* discard size of profile data */
            io::read_le_int(stream)!; /* discard reserved */
        }
    }
}

fn void set_mask_defaults(Data *info, int compress) @local
{
    if (compress != 0) return;

    switch (info.bpp) {
    case 16:
        info.mr = 31u << 10;
        info.mg = 31u << 5;
        info.mb = 31u << 0;
        info.ma = 0;
    case 32:
        info.mr = 0xffu << 16;
        info.mg = 0xffu << 8;
        info.mb = 0xffu << 0;
        info.ma = 0;
    default:
        info.mr = info.mg = info.mb = info.ma = 0;
    }
}

const uint[9] MUL_TABLE @local = {
    0,
    0xff/*0b11111111*/, 0x55/*0b01010101*/, 0x49/*0b01001001*/, 0x11/*0b00010001*/,
    0x21/*0b00100001*/, 0x41/*0b01000001*/, 0x81/*0b10000001*/, 0x01/*0b00000001*/,
};

const uint[9] SHIFT_TABLE @local = { 0, 0, 0, 1, 0, 2, 4, 6, 0 };

fn int shiftsigned(uint v, int shift, int bits) @local
{
   if (shift < 0) {
      v <<= -shift;
   } else {
      v >>= shift;
   }

   v >>= (8 - bits);
   return (int) (v * MUL_TABLE[bits]) >> SHIFT_TABLE[bits];
}

fn int bitcount(uint a) @local
{
    a = (a & 0x55555555) + ((a >>  1) & 0x55555555);
    a = (a & 0x33333333) + ((a >>  2) & 0x33333333);
    a = (a + (a >> 4)) & 0x0f0f0f0f;
    a = (a + (a >> 8));
    a = (a + (a >> 16));

    return (int) a & 0xff;
}
