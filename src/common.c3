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

    INVALID_FRAME
}

enum Channel : char(int pixel_sz) {
    UNKNOWN { 0 },

    GRAY { 1 },
    GRAY_ALPHA { 2 },
    RGB { 3 },
    RGBA { 4 }
}

/* Don't know about this
enum Depth : char(int bytes) {
    U8 { 1 },
    U16 { 2 },
    F32 { 4 }
}
*/

enum Type : char {
    UNKNOWN,
    BMP,
    TGA,
    PNG
}

struct Info {
    Type type;
    Channel channel;
    /* likewise 
    Depth depth;
    */

    int width, height;

    bitstruct : char {
        bool is_16_bit;
        bool is_hdr;
        bool is_iphone_png;
        bool is_animated;
    }
}

alias Gray8 = char;
alias GrayAlpha8 = char[<2>];
alias Rgb8 = char[<3>];
alias Rgba8 = char[<4>];

union Frame {
    Gray8[] gray;
    GrayAlpha8[] gray_alpha;
    Rgb8[] rgb;
    Rgba8[] rgba;
}

alias NextFrameFn = fn Frame?(Image*);
alias ResetFn = fn void?(Image*);
alias DestroyFn = fn void?(Animation*);

struct Animation {
    Duration[] delays;
    int frame_count, loop_count;

    NextFrameFn next;
    <* decoder's opaque context *>
    void *ctx;

    ResetFn reset;
    DestroyFn destroy;
}

struct Image {
    inline Info info;
    char[] data;

    <* use if .is_animated is true *>
    Animation anim;
}
