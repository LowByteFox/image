/* SPDX-License-Identifier: ISC */
module std::gfx::image::ff;

import std::io;

excuse {
    NOT_FARBFELD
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
        .type = FARBFELD,
        .channel = RGBA,
        .depth = U16,

        .alloc = alloc,
    };

    if (!is_farbfeld(stream)) return NOT_FARBFELD~;

    uint w = io::read_be_uint(stream)!;
    uint h = io::read_be_uint(stream)!;

    if (w == 0 || h == 0) return image::INVALID_DIMENSIONS~;
    if (w > image::MAX_DIMENSIONS || h > image::MAX_DIMENSIONS)
    {
        return image::DIMENSIONS_TOO_LARGE~;
    }

    image.width = (int) w;
    image.height = (int) h;

    sz alloc_size = ((sz) image.width).overflow_mul(image.height).
        overflow_mul(image.channel.pixel_sz).overflow_mul(image.depth.bytes) ?? 
            image::DIMENSIONS_TOO_LARGE~!;

    char[] data = alloc::new_array_try(alloc, char, alloc_size)!;
    defer catch alloc::free(alloc, data);
    Rgba16[] u16 = ((GfxFrame) data).as(Rgba16);

    for (sz y = 0; y < image.height; y++) {
        for (sz x = 0; x < image.width; x++) {
            u16[y * image.width + x][0] = io::read_be_ushort(stream)!;
            u16[y * image.width + x][1] = io::read_be_ushort(stream)!;
            u16[y * image.width + x][2] = io::read_be_ushort(stream)!;
            u16[y * image.width + x][3] = io::read_be_ushort(stream)!;
        }
    }

    image.data = (GfxFrame) data;
    return image;
}

/* utils */
fn bool is_farbfeld(InStream stream) @local
{
    foreach (c : "farbfeld") {
        if ((stream.read_byte() ?? 0) != c) return false;
    }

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

    return is_farbfeld(stream);
}
