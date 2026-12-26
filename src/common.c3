/* SPDX-License-Identifier: ISC */
module std::gfx::image;

/* XXX: needs to be somehow configurable */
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
    CHECKSUM_FAILED
}

enum Channel : (int pixel_sz) {
    UNKNOWN { 0 },

    GRAY { 1 },
    GRAY_ALPHA { 2 },
    RGB { 3 },
    RGBA { 4 }
}

enum Type {
    UNKNOWN,
    BMP,
    TGA,
    PNG
}

struct Info {
    Type type;
    Channel channel;

    int width, height;

    bitstruct : char {
        bool is_16_bit;
        bool is_hdr;
        bool is_iphone_png;
    }
}

struct Image {
    inline Info info;

    union {
        union pixels {
            char[] gray;
            char[<2>][] gray_alpha;
            char[<3>][] rgb;
            char[<4>][] rgba;
        }

        char[] raw;
    }
}
