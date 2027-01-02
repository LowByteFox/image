/* SPDX-License-Identifier: ISC */
module std::gfx::image::qoi;
/* just wrapped stdlib
 * custom impl would be better for streaming purposes as well
 */

import std::compression::qoi;
import std::io;

fn GfxImage? load(Allocator alloc, InStream stream) @private
{
    GfxImage image = {
        .alloc = alloc
    };

    @pool() {
        char[] full = io::read_fully(tmem, stream)!;

        QOIDesc desc;

        image.data = (GfxFrame) qoi::decode(alloc, full, &desc)!;
        image.type = QOI;
        image.channel = (GfxChannel) desc.channels;
        image.depth = U8;
        image.width = desc.width;
        image.height = desc.height;
    };

    return image;
}

/* utils */
fn bool is_qoi(InStream stream)
{
    foreach (c : "qoif") {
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

    return is_qoi(stream);
}
