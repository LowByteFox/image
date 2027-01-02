/* SPDX-License-Identifier: ISC */
module std::gfx::image;

import std::gfx::image::bmp @public;
import std::gfx::image::tga @public;
import std::gfx::image::png @public;
import std::gfx::image::gif @public;
import std::gfx::image::jpg @public;
import std::gfx::image::qoi @public;

/* niche */
import std::gfx::image::ff @public;

import std::io;

excuse {
    NO_DECODER
}

<*
 Load an image from a file,
 ensure the allocator outlives the image
*>
fn GfxImage? load(Allocator allocator, String path)
{
    File *on_heap = alloc::new_try(allocator, File)!;
    defer catch alloc::free(allocator, on_heap);

    *on_heap = file::open(path, "rb")!;
    defer catch (void) on_heap.close();

    GfxImage res = load_from_stream(allocator, on_heap, true)!;

    /* Loaded as a static image, no need to hold this */
    if (!res.anim)
    {
        (void) on_heap.close();
        alloc::free(allocator, on_heap);
    }

    return res;
}

<*
 Load an image from memory,
 ensure the allocator and the buffer outlives the image
*>
fn GfxImage? load_from_memory(Allocator allocator, char[] buffer)
{
    ByteReader *on_heap = alloc::new_try(allocator, ByteReader)!;
    defer catch alloc::free(allocator, on_heap);

    *on_heap = io::wrap_bytes(buffer);
    GfxImage res = load_from_stream(allocator, on_heap, true)!;

    /* Loaded as a static image, no need to hold this */
    if (!res.anim) alloc::free(allocator, on_heap);

    return res;
}

<*
 Load an image from stream,
 ensure the allocator and stream outlives the image

 If you don't know what you're doing, leave internally_owned as is

 @require &stream.seek != null : "Stream has to be seekable"
 @require &stream.cursor != null : "Stream has to tell cursor position"
*>
fn GfxImage? load_from_stream(Allocator allocator, InStream stream,
    bool internally_owned = false)
{
    foreach (l : custom_loaders)
    {
        if (l.test(stream) ?? false) return l.load(allocator, stream, internally_owned);
    }

    if (bmp::test(stream) ?? false) return bmp::load(allocator, stream);
    if (tga::test(stream) ?? false) return tga::load(allocator, stream);
    if (jpg::test(stream) ?? false) return jpg::load(allocator, stream);
    if (qoi::test(stream) ?? false) return qoi::load(allocator, stream);
    if (ff::test(stream) ?? false)  return ff::load(allocator, stream);
    if (png::test(stream) ?? false) return png::load(allocator, stream, internally_owned);
    if (gif::test(stream) ?? false) return gif::load(allocator, stream, internally_owned);

    return NO_DECODER~;
}
