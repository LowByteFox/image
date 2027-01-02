/* SPDX-License-Identifier: ISC */
module std::gfx::image;

import std::io;

interface GfxLoader {
    <*
     Test if header matches. Make sure to rewind to the start

     @require &stream.seek != null : "Stream has to be seekable"
     @require &stream.cursor != null : "Stream has to tell cursor position"
    *>
    fn bool? test(InStream stream);

    <*
     Load an image, if manage is true and the image is animated, you are
     responsible of allocator allocated InStream, rest assured it's either
     File or ByteReader, nothing else.
    *>
    fn GfxImage? load(Allocator allocator, InStream stream, bool manage = false);
}

GfxLoader[] custom_loaders @private;

<*
 If you're a library, don't use this. Instead tell the user how in the case
 other loaders are involved.
*>
fn void set_loaders(GfxLoader[] loaders) => custom_loaders = loaders;
