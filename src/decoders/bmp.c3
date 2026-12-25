/* SPDX-License-Identifier: ISC */
module std::gfx::image::bmp;

import std::io, std::math;
import std::gfx::image @public;

excuse {
    NOT_BMP,
    BAD_BMP,
    UNKNOWN_BMP_TYPE,
    BMP_UNSUPPORTED_LRE,
    CORRUPT_BMP,
}

fn Image? decode(Allocator alloc, char[] data) @inline
{
    ByteReader stream @noinit;
    stream.init(data);

    return load(alloc, &stream);
}

fn Image? read(Allocator alloc, String filename) @inline
    => load(alloc, &&file::open(filename, "rb"));

fn Image? load(Allocator alloc, InStream stream)
{
    Image image @noinit;
    Data info @noinit;
    char[<4>][256] pal @noinit;

    int psize;
    uint mr, mg, mb, ma, all_a;
    int read_so_far;

    info.all_a = 255;
    if (catch why = parse_header(stream, &info, &image)) return why~;

    if (image.height > image::MAX_DIMENSIONS || image.height < -image::MAX_DIMENSIONS ||
        !image.height || image.width > image::MAX_DIMENSIONS || image.width <= 0)
    {
        return image::IMAGE_TOO_LARGE~;
    }

    bool flip_vertically = image.height > 0;
    image.height = math::abs(image.height);

    mr = info.mr;
    mg = info.mg;
    mb = info.mb;
    ma = info.ma;
    all_a = info.all_a;

    read_so_far = info.hsz + info.extra_read;
    if (info.offset < read_so_far) return CORRUPT_BMP~;

    if (info.hsz == 12) {
        if (info.bpp < 24) psize = (info.offset - read_so_far) / 3;
    } else {
        if (info.bpp < 16) psize = (info.offset - read_so_far) >> 2;
    }

    if (!psize)
    {
        int header_limit = 1024;
        int extra_data_limit = 256 * 4;

        switch {
        case read_so_far <= 0 || read_so_far > header_limit:
            return CORRUPT_BMP~;
        case info.offset < read_so_far || info.offset - read_so_far > extra_data_limit:
            return CORRUPT_BMP~;
        default:
            io::skip(stream, (sz) info.offset - read_so_far)!;
        }
    }

    if (info.bpp == 24 && ma == 0xff000000) {
        image.channel = RGB;
    } else {
        image.channel = ma ? RGBA : RGB;
    }

    /* TODO: perform sanity check */

    char[] out = alloc::new_array_try(alloc, char, (sz) image.width * image.height * image.channel.pixel_sz)!;
    defer catch alloc::free(alloc, out);

    if (info.bpp < 16) {
        if (psize == 0 || psize > 256) return CORRUPT_BMP~;

        mem::set(&pal, 0, $Typeof(pal)::size);

        for (int i = 0; i < psize; i++)
        {
            pal[i][2] = stream.read_byte()!;
            pal[i][1] = stream.read_byte()!;
            pal[i][0] = stream.read_byte()!;
            if (info.hsz != 12) stream.read_byte()!;
            pal[1][3] = 255;
        }

        io::skip(stream, (sz) info.offset - info.extra_read - info.hsz - (sz) psize * (info.hsz == 12 ? 3 : 4))!;
        int width, pad, z;

        switch {
        case info.bpp == 1: width = (image.width + 7) >> 3;
        case info.bpp == 4: width = (image.width + 1) >> 1;
        case info.bpp == 8: width = image.width;
        default:
            return CORRUPT_BMP~;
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
                for (int i = 0; i < image.width; i++)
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
        int z, easy, width, pad;
        char alpha_override;

        switch {
        case info.bpp == 24: width = 3 * image.width;
        case info.bpp == 16: width = 2 * image.width;
        default: width = 0;
        }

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
            if (!mr || !mg || !mb) return CORRUPT_BMP~;

            rshift = high_bit(mr) - 7; rcount = bitcount(mr);
            gshift = high_bit(mg) - 7; gcount = bitcount(mg);
            bshift = high_bit(mb) - 7; bcount = bitcount(mb);
            ashift = high_bit(ma) - 7; acount = bitcount(ma);

            if (rcount > 8 || gcount > 8 || bcount > 8 || acount > 8) return CORRUPT_BMP~;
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
                    all_a |= a;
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
                    all_a |= a;
                    if (image.channel == RGBA) out[z++] = (char) a & 0xff;
                }
            }

            io::skip(stream, pad)!;
        }
    }

    image.raw = out;

    if (image.channel == RGBA && all_a == 0)
    {
        for (int i = image.width * image.height - 1; i >= 0; i--)
        {
            image.pixels.rgba[i][3] = 255;
        }
    }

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
    uint mr, mg, mb, ma, all_a;
    int extra_read;
}

fn void? parse_header(InStream stream, Data *info, Image *img) @local
{
    int hsz;

    if ((stream.read_byte() ?? 0) != 'B') return NOT_BMP~;
    if ((stream.read_byte() ?? 0) != 'M') return NOT_BMP~;

    (void) io::read_le_int(stream); /* discard filesize */
    (void) io::read_le_short(stream); /* discard reserved */
    (void) io::read_le_short(stream); /* discard reserved */

    info.offset = io::read_le_int(stream)!;
    info.hsz = hsz = io::read_le_int(stream)!;
    info.mr = info.mg = info.mb = info.ma = 0;
    info.extra_read = 14;

    if (info.offset < 0) return BAD_BMP~;

    if (hsz != 12 && hsz != 40 && hsz != 56 && hsz != 108 && hsz != 124) return UNKNOWN_BMP_TYPE~;

    if (hsz == 12) {
        img.width = io::read_le_ushort(stream)!;
        img.height = io::read_le_ushort(stream)!;
    } else {
        img.width = io::read_le_int(stream)!;
        img.height = io::read_le_int(stream)!;
    }

    if ((io::read_le_short(stream) ?? 0) != 1) return BAD_BMP~;

    info.bpp = io::read_le_short(stream)!;
    if (hsz == 12) return;

    int compress = io::read_le_int(stream)!;
    switch (compress) {
    case 1:
    case 2:
        return BMP_UNSUPPORTED_LRE~;
    case 3:
        if (info.bpp != 16 && info.bpp != 32) return BAD_BMP~;
    default:
        if (compress >= 4) return image::UNSUPPORTED_COMPRESSION~;
    }

    (void) io::read_le_int(stream); /* discard sizeof */
    (void) io::read_le_int(stream); /* discard hres */
    (void) io::read_le_int(stream); /* discard vres */
    (void) io::read_le_int(stream); /* discard colorsused */
    (void) io::read_le_int(stream); /* discard max important */

    if (hsz == 40) {
        if (info.bpp == 16 || info.bpp)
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
                if (info.mr == info.mg && info.mg == info.mb) return BAD_BMP~;
            default:
                return BAD_BMP~;
            }
        }
    } else {
        /* V3/V4/V5 */
        if (hsz != 56 && hsz != 108 && hsz != 124) return BAD_BMP~;

        info.mr = io::read_le_uint(stream)!;
        info.mg = io::read_le_uint(stream)!;
        info.mb = io::read_le_uint(stream)!;
        info.ma = io::read_le_uint(stream)!;

        if (compress != 3) set_mask_defaults(info, compress);

        if (hsz >= 108)
        {
            (void) io::read_le_int(stream); /* discard color space */
            
            for (int i = 0; i < 12; i++)
            {
                (void) io::read_le_int(stream); /* discard color space */
            }
        }

        if (hsz == 124)
        {
            (void) io::read_le_int(stream); /* discard rendering intent */
            (void) io::read_le_int(stream); /* discard offset of profile data */
            (void) io::read_le_int(stream); /* discard size of profile data */
            (void) io::read_le_int(stream); /* discard reserved */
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
        info.all_a = 0;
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

fn int high_bit(uint z) @local
{
    int n=0;
    if (z == 0) return -1;
    if (z >= 0x10000) { n += 16; z >>= 16; }
    if (z >= 0x00100) { n +=  8; z >>=  8; }
    if (z >= 0x00010) { n +=  4; z >>=  4; }
    if (z >= 0x00004) { n +=  2; z >>=  2; }
    if (z >= 0x00002) { n +=  1;/* >>=  1;*/ }

    return n;
}
