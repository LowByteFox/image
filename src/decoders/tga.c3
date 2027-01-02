/* SPDX-License-Identifier: ISC */
module std::gfx::image::tga;

import std::io;
import std::gfx::image @public;

excuse {
    NOT_TGA,
    UNSUPPORTED_CHANNEL,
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
        .alloc = alloc
    };

    int offset = stream.read_byte()!;
    int cmap_type = stream.read_byte()!;
    if (cmap_type > 1) return NOT_TGA~;
    bool indexed = cmap_type == 1;
    int type = stream.read_byte()!;
    bool is_rle = false;
    ushort palette_start = io::read_le_ushort(stream)!;
    ushort palette_len = io::read_le_ushort(stream)!;
    int palette_bits = stream.read_byte()!;
    io::read_le_ushort(stream)!; /* unsed x origin */
    io::read_le_ushort(stream)!; /* unsed y origin */
    ushort w = io::read_le_ushort(stream)!;
    ushort h = io::read_le_ushort(stream)!;
    int bpp = stream.read_byte()!;
    GfxChannel comp;
    bool is_rgb16 = false;
    char desc = stream.read_byte()!;

    char[] data;
    char[4] raw_data;

    int rle_count = 0;
    int rle_repeating = 0;
    bool read_next_pixel = true;

    switch {
    case !w || !h: return image::INVALID_DIMENSIONS~;
    case w > image::MAX_DIMENSIONS || h > image::MAX_DIMENSIONS: return image::DIMENSIONS_TOO_LARGE~;
    }

    if (indexed) {
        if (type != 1 && type != 9) return NOT_TGA~;
        if (bpp != 8 && bpp != 16) return image::UNSUPPORTED_DEPTH~;
    } else {
        switch (type) {
        case 2: case 3: case 10: case 11:
            break;
        default:
            return NOT_TGA~;
        }
    }

    if (type >= 8)
    {
        type -= 8;
        is_rle = true;
    }

    if (indexed) {
        comp = get_comp(palette_bits, false, &is_rgb16);
    } else {
        comp = get_comp(bpp, type == 3, &is_rgb16);
    }

    if (comp == UNKNOWN) return UNSUPPORTED_CHANNEL~;

    image.width = w;
    image.height = h;
    image.channel = comp;

    sz data_len = ((sz) image.width).overflow_mul(image.height)
        .overflow_mul(image.channel.pixel_sz) ?? image::DIMENSIONS_TOO_LARGE~!;
    data = alloc::new_array_try(alloc, char, data_len)!;
    defer catch alloc::free(alloc, data);

    io::skip(stream, offset)!;

    sz pixel_count = (sz) w * h;
    if (!indexed && !is_rle && !is_rgb16) {
        io::read_all(stream, data)!;
    } else {
        @pool()
        {
            char[] palette;

            if (indexed)
            {
                if (!palette_len) return image::INVALID_PALETTE~;

                io::skip(stream, palette_start)!;

                sz pal_bytes = ((sz) palette_len)
                    .overflow_mul(comp.pixel_sz) ?? image::INVALID_PALETTE~!;

                palette = alloc::new_array_try(tmem, char, pal_bytes)!;

                if (is_rgb16) {
                    char *entry = palette.ptr;
                    assert(comp == RGB, "Only RGB is supported");

                    for (ushort i = 0; i < palette_len; i++)
                    {
                        read_rgb16(stream, entry)!;
                        entry += comp.pixel_sz;
                    }
                } else {
                    io::read_all(stream, palette)!;
                }
            }

            for (sz i = 0; i < pixel_count; i++)
            {
                if (is_rle) {
                    if (!rle_count) {
                        char rle_cmd = stream.read_byte()!;

                        rle_count = 1 + (rle_cmd & 127);
                        rle_repeating = rle_cmd >> 7;

                        read_next_pixel = true;
                    } else if (!rle_repeating) {
                        read_next_pixel = true;
                    }
                } else {
                    read_next_pixel = true;
                }

                if (read_next_pixel)
                {
                    if (indexed) {
                        sz pal_idx = (bpp == 8) ? stream.read_byte()! :
                            io::read_le_ushort(stream)!;
                        if (pal_idx >= palette_len) pal_idx = 0;

                        pal_idx *= comp.pixel_sz;

                        raw_data[:comp.pixel_sz] = palette[pal_idx : comp.pixel_sz];
                    } else if (is_rgb16) {
                        assert(comp == RGB, "Only RGB is supported");
                        read_rgb16(stream, &raw_data)!;
                    } else {
                        if (catch err = io::read_all(stream, raw_data[:comp.pixel_sz]))
                        {
                            if (err == io::UNEXPECTED_EOF) return io::EOF~;

                            return err~;
                        }
                    }

                    read_next_pixel = false;
                }

                data[i * comp.pixel_sz : comp.pixel_sz] = raw_data[:comp.pixel_sz];

                rle_count--;
            }
        };
    }

    image.data = (GfxFrame) data;

    if (desc & 0x10) image::horizontal_flip(&image);
    if (!(desc & 0x20)) image::vertical_flip(&image);

    if (comp >= RGB && !is_rgb16)
    {
        char *pixel = data.ptr;
        for (sz i = 0; i < pixel_count; i++)
        {
            @swap(pixel[0], pixel[2]);
            pixel += comp.pixel_sz;
        }
    }

    image.type = TGA;
    image.depth = U8;
    return image;
}

/* utils */
fn GfxChannel get_comp(int bpp, bool is_gray, bool *is_rgb16) @local
{
    if (is_rgb16) *is_rgb16 = false;
    if (is_gray && bpp == 16) return GRAY_ALPHA;
    if (bpp == 15 || bpp == 16)
    {
        if (is_rgb16) *is_rgb16 = true;
        return RGB;
    }

    switch (bpp) {
    case 8: return GRAY;
    case 24: return RGB;
    case 32: return RGBA;
    default: return UNKNOWN;
    }
}

fn bool is_tga(InStream stream) @local
{
    int w, h, type, bpp, cmap_bpp, cmap_type;
    sz size;
    GfxChannel comp;

    if (catch stream.read_byte()) return false; /* discard offset */
    cmap_type = stream.read_byte() ?? 2;
    if (cmap_type > 1) return false;

    type = stream.read_byte() ?? 0;
    if (cmap_type == 1) {
        if (type != 1 && type != 9) return false;
        if (catch io::skip(stream, 4)) return false;

        size = stream.read_byte() ?? 0;

        switch (size) {
        case 8: case 15: case 16: case 24: case 32:
            break;
        default:
            return false;
        }

        if (catch io::skip(stream, 4)) return false;

        cmap_bpp = (int) size;
    } else {
        switch (type) {
        case 2: case 3: case 10: case 11:
            break;
        default:
            return false;
        }

        if (catch io::skip(stream, 9)) return false;
        cmap_bpp = 0;
    }

    w = io::read_le_ushort(stream) ?? 0;
    h = io::read_le_ushort(stream) ?? 0;
    if (w < 1 || h < 1) return false;

    bpp = stream.read_byte() ?? 1;
    if (catch stream.read_byte()) return false; /* discard desc/alpha bits */
    if (cmap_bpp != 0) {
        switch (bpp) {
        case 8: case 16:
            break;
        default:
            return false;
        }

        comp = get_comp(cmap_bpp, false, null);
    } else {
        comp = get_comp(bpp, (type == 3) || (type == 11), null);
    }

    if (comp == UNKNOWN) return false;
    return true; /* seems to have passed everything */
}

<*
 @require &stream.seek != null : "Stream has to be seekable"
 @require &stream.cursor != null : "Stream has to support position"
*>
fn bool? test(InStream stream)
{
    sz off = stream.cursor()!;
    defer (void) stream.seek(off);

    return is_tga(stream);
}

fn void? read_rgb16(InStream stream, char *out) @local
{
    ushort px = io::read_le_ushort(stream)!;
    ushort five_bit_mask = 31;

    int r = (px >> 10) & five_bit_mask;
    int g = (px >> 5) & five_bit_mask;
    int b = px & five_bit_mask;

    out[0] = (char) ((r * 255) / 31);
    out[1] = (char) ((g * 255) / 31);
    out[2] = (char) ((b * 255) / 31);
}
