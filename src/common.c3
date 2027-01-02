/* SPDX-License-Identifier: ISC */
module std::gfx::image;

import std::time;

/* XXX: needs to be somehow configurable? */
const MAX_DIMENSIONS = 1 << 24;

excuse {
    INVALID_HEADER,
    INVALID_DIMENSIONS,
    DIMENSIONS_TOO_LARGE,
    UNSUPPORTED_DEPTH,
    UNSUPPORTED_COMPRESSION,
    INVALID_PALETTE,
    INVALID_MASK,
    CORRUPT_DATA,
    CHECKSUM_FAILED,

    INVALID_FRAME,
    NO_MORE_FRAMES
}

enum GfxChannel : char(int pixel_sz) {
    UNKNOWN { 0 },

    GRAY { 1 },
    GRAY_ALPHA { 2 },
    RGB { 3 },
    RGBA { 4 }
}

enum GfxDepth : char(int bytes) {
    UNKNOWN { 0 },
    U8 { 1 },
    U16 { 2 },
}

enum GfxType : char {
    UNKNOWN,
    BMP,
    TGA,
    PNG,
    GIF,
    JPEG,
    QOI,

    /* niche */
    FARBFELD,

    CUSTOM /* for custom loaders */
}

struct GfxInfo {
    GfxType type;
    GfxChannel channel;
    GfxDepth depth;

    int width, height;

    bitstruct : char {
        bool is_hdr;
        bool is_iphone_png;
    }
}

alias Gray8 = char;
alias GrayAlpha8 = char[<2>];
alias Rgb8 = char[<3>];
alias Rgba8 = char[<4>];
alias Rgba16 = ushort[<4>];

typedef GfxFrame = inline char[];

<*
 @require type_any_of($Type, Gray8, GrayAlpha8, Rgb8, Rgba8, Rgba16) : "Only use supported type"
*>
macro GfxFrame.as(self, $Type) => (($Type*) self.ptr)[:self.len / $Type::size];

struct GfxAnimFrame {
    GfxFrame frame;
    Duration show_for;
}

struct GfxAnimInfo {
    int frame_count, loop_count;
}

interface GfxAnimation {
    fn GfxAnimFrame? next();
    fn void? reset();
    fn void destroy();

    fn GfxAnimInfo details();
}

struct GfxImage {
    inline GfxInfo info;
    GfxFrame data;

    Allocator alloc;
    GfxAnimation anim;
}

fn void GfxImage.destroy(&self)
{
    if (self.data) 
    {
        alloc::free(self.alloc, self.data);
        self.data = {};
    }

    if (self.anim)
    {
        self.anim.destroy();
        self.anim = {};
    }
}
