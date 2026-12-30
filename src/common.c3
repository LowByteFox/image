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

enum Channel : char(int pixel_sz) {
    UNKNOWN { 0 },

    GRAY { 1 },
    GRAY_ALPHA { 2 },
    RGB { 3 },
    RGBA { 4 }
}

enum Depth : char(int bytes) {
    UNKNOWN { 0 },
    U8 { 1 },
    U16 { 2 },
    F32 { 4 }
}

enum Type : char {
    UNKNOWN,
    BMP,
    TGA,
    PNG,
    GIF
}

struct Info {
    Type type;
    Channel channel;
    Depth depth;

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

union Frame {
    char[] raw;

    Gray8[] gray8;
    GrayAlpha8[] gray_alpha8;
    Rgb8[] rgb8;
    Rgba8[] rgba8;
    Rgba16[] rgba16;
}

struct NextFrame {
    Frame frame;
    Duration show_for;
}

struct AnimationDetails {
    int frame_count, loop_count;
}

interface Animation {
    fn NextFrame? next();
    fn void? reset();
    fn void destroy();

    fn AnimationDetails details();
}

struct Image {
    inline Info info;
    char[] data;

    Allocator alloc;
    Animation anim;
}

struct BakedAnimation {
    Frame[] frames;
    Duration[] delays;
    <* 0 means infinite, N means N times *>
    int loop_count;
}

fn void Image.destroy(&self)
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
