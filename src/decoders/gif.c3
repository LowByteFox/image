/* SPDX-License-Identifier: ISC */
module std::gfx::image::gif;

import std::bits, std::io, std::time;

excuse {
    CORRUPT_GIF,
    MISSING_COLOR_TABLE
}

fn GfxImage? decode(Allocator alloc, char[] data) @inline @private @feat(TESTING)
{
    ByteReader *reader = alloc::new_try(alloc, ByteReader)!;
    defer catch alloc::free(alloc, reader);

    *reader = io::wrap_bytes(data);
    GfxImage res = load(alloc, reader, true)!;

    if (!res.anim) alloc::free(alloc, reader);

    return res;
}

fn GfxImage? read(Allocator alloc, String filename) @inline @private @feat(TESTING)
{
    File *file = alloc::new_try(alloc, File)!;
    defer catch alloc::free(alloc, file);

    *file = file::open(filename, "rb")!;
    defer catch (void) file.close();

    GfxImage res = load(alloc, file, true)!;

    if (!res.anim)
    {
        (void) file.close();
        alloc::free(alloc, file);
    }

    return res;
}

fn GfxImage? load(Allocator alloc, InStream stream, bool is_owned = false) @private
{
    GfxImage image = {
        .alloc = alloc
    };

    Gif gif;
    load_header(&gif, stream, &image.channel)!;
    sz start_cursor = stream.cursor()!;

    sz alloc_size = ((sz) gif.w).overflow_mul(gif.h)
        .overflow_mul(image.channel.pixel_sz) ?? image::DIMENSIONS_TOO_LARGE~!;

    gif.out = alloc::new_array_try(alloc, char, alloc_size)!;
    defer catch if (gif.out) alloc::free(alloc, gif.out);

    char[] dummy_saved;
    bool dummy_has_saved;
    load_next(&gif, alloc, stream, true, &dummy_saved, &dummy_has_saved)!;

    int extra_frames = scan_remaining_frames(stream, &gif.has_loop, &gif.loop_count)!;

    image.width = gif.w;
    image.height = gif.h;
    image.depth = U8;
    image.type = GIF;
    image.data = (GfxFrame) gif.out;

    if (extra_frames > 0)
    {
        GifAnimation *anim = alloc::new_try(alloc, GifAnimation)!;
        defer catch alloc::free(alloc, anim);

        char[] canvas = alloc::new_array_try(alloc, char, alloc_size)!;
        defer catch alloc::free(alloc, canvas);

        *anim = {
            .alloc = alloc,
            .stream = stream,
            .gif = gif,
            .start_cursor = start_cursor,
            .frame_count = 1 + extra_frames,
            .loop_count = gif.has_loop ? gif.loop_count : 1,
            .is_owned_stream = is_owned,
        };

        anim.gif.out = canvas;
        anim.gif.color_table = {};

        anim.reset()!;
        image.anim = anim;
    }

    return image;
}

/* utils */
struct Gif @local {
    int w, h;
    char[] out;
    int flags, bgindex, ratio, transparent, eflags;
    bool has_loop;
    int loop_count;
    char[<3>][] color_table;
    sz parse, step;
    int lflags;
    sz start_x, start_y;
    sz max_x, max_y;
    sz cur_x, cur_y;
    sz line_size;
    int delay;
    char[4096 + 1] suffix;
    ushort[4096 + 1] prefix;
    char[<3>][256] pal;
    char[<3>][256] lpal;
}

fn void? load_next(Gif *gif, Allocator alloc, InStream stream,
    bool first_frame, char[] *saved, bool *has_saved)
    @local
{
    int dispose;
    int x, y, w, h;

    if (!first_frame)
    {
        dispose = (gif.eflags & 0x1C) >> 2;
        if (dispose == 3 && !(*has_saved)) dispose = 2;

        if (gif.max_x > gif.start_x)
        {
            if (dispose == 3) {
                sz row_bytes = gif.max_x - gif.start_x;
                for (sz row = gif.start_y; row < gif.max_y; row += gif.line_size)
                {
                    mem::copy(&gif.out[row + gif.start_x],
                        &(*saved)[row + gif.start_x], row_bytes);
                }
            } else if (dispose == 2) {
                char[4] bg = { 0, 0, 0, 0 };

                if (gif.bgindex >= 0 && gif.transparent < 0)
                {
                    bg[0] = gif.pal[gif.bgindex][0];
                    bg[1] = gif.pal[gif.bgindex][1];
                    bg[2] = gif.pal[gif.bgindex][2];
                    bg[3] = 255;
                }

                for (sz row = gif.start_y; row < gif.max_y; row += gif.line_size)
                {
                    for (sz col_x = gif.start_x; col_x < gif.max_x; col_x++)
                    {
                        gif.out[row + col_x] = bg[col_x & 3];
                    }
                }
            }
        }
    }

    gif.eflags = 0;
    gif.transparent = -1;
    gif.delay = 0;

    for (;;)
    {
        char tag = stream.read_byte()!;

        switch (tag) {
        case 0x2C: /* Image Descriptor */
            x = io::read_le_ushort(stream)!;
            y = io::read_le_ushort(stream)!;
            w = io::read_le_ushort(stream)!;
            h = io::read_le_ushort(stream)!;

            if (((x + w) > (gif.w)) || ((y + h) > (gif.h))) return CORRUPT_GIF~;

            gif.line_size = (sz) gif.w * 4;
            gif.start_x = (sz) x * 4;
            gif.start_y = (sz) y * gif.line_size;
            gif.max_x = gif.start_x + (sz) w * 4;
            gif.max_y = gif.start_y + h * gif.line_size;
            gif.cur_x = gif.start_x;
            gif.cur_y = gif.start_y;

            /*
             * if the width of the specified rectangle is 0, that means
             * we may not see *any* pixels or the image is malformed;
             * to make sure this is caught, move the current y down to
             * max_y (which is what out_gif_code checks).
             */
             if (w == 0) gif.cur_y = gif.max_y;

             gif.lflags = stream.read_byte()!;

             if (gif.lflags & 0x40) {
                 gif.step = 8 * gif.line_size;
                 gif.parse = 3;
             } else {
                 gif.step = gif.line_size;
                 gif.parse = 0;
             }

             if (gif.lflags & 0x80) {
                 mem::set(&gif.lpal, 0, $Typeof(gif.lpal)::size);
                 parse_colortable(stream, &gif.lpal, 2 << (gif.lflags & 7))!;
                 gif.color_table = &gif.lpal;
             } else if (gif.flags & 0x80) {
                 gif.color_table = &gif.pal;
             } else {
                 return MISSING_COLOR_TABLE~;
             }

            /*
             * if we have a background color set and no transparent color, first frame should clear to background
             * first frame needs to initialize the image
             */
             if (first_frame && gif.bgindex >= 0 && gif.transparent < 0)
             {
                 char[4] bg = { 0, 0, 0, 0xFF };
                 for (x = 0; x < 3; x++) bg[x] = gif.pal[gif.bgindex][x];

                 for (sz i = 0; i < gif.h * gif.line_size; i++) gif.out[i] = bg[i & 3];
             }

             if (!first_frame && (gif.eflags & 0x1C) == 0x0C)
             {
                 if (!(*saved)) *saved = alloc::new_array_try(alloc, char,
                        gif.out.len)!;

                 if (gif.max_x > gif.start_x)
                 {
                     sz row_bytes = gif.max_x - gif.start_x;

                     for (sz row = gif.start_y; row < gif.max_y; row += gif.line_size)
                     {
                         mem::copy(&(*saved)[row + gif.start_x],
                            &gif.out[row + gif.start_x], row_bytes);
                     }
                 }

                 *has_saved = true;
             } else {
                 *has_saved = false;
             }

             process_raster(gif, stream)!;
             return;
        case 0x21: /* Comment Extension */
            int len;
            int ext = stream.read_byte()!;

            /* Graphic Control Extension */
            if (ext == 0xF9)
            {
                len = stream.read_byte()!;
                if (len == 4) {
                    gif.eflags = stream.read_byte()!;

                    /* delay - 1/100th of a second, saving as 1/1000ths */
                    gif.delay = 10 * io::read_le_ushort(stream)!;

                    gif.transparent = stream.read_byte()!;
                    if ((gif.eflags & 0x01) == 0) gif.transparent = -1;
                } else {
                    io::skip(stream, len)!;
                    break;
                }
            } else if (ext == 0xFF) {
                parse_app_extension(stream, &gif.has_loop, &gif.loop_count)!;
                break;
            }

            while ((len = stream.read_byte()!) != 0) io::skip(stream, len)!;
        case 0x3B: /* gif stream termination code */
            return image::NO_MORE_FRAMES~!;
        default:
            return CORRUPT_GIF~;
        }
    }
}

fn void? parse_app_extension(InStream stream, bool *has_loop, int *loop_count) @local
{
    int len = stream.read_byte()!;
    if (len == 0) return;

    if (len == 11) {
        char[11] app_id;
        io::read_all(stream, &app_id)!;

        if ((String) app_id[..] == "NETSCAPE2.0" || (String) app_id[..] == "ANIMEXTS1.0")
        {
            while ((len = stream.read_byte()!) != 0)
            {
                if (len == 3)
                {
                    char sub_id = stream.read_byte()!;
                    ushort count = io::read_le_ushort(stream)!;
                    if (sub_id == 1)
                    {
                        *has_loop = true;
                        *loop_count = count == 0 ? 0 : (int) count + 1;
                    }
                } else {
                    io::skip(stream, len)!;
                }
            }

            return;
        }
    } else {
        io::skip(stream, len)!;
    }

    while ((len = stream.read_byte()!) != 0) io::skip(stream, len)!;
}

fn int? scan_remaining_frames(InStream stream, bool *has_loop, int *loop_count) @local
{
    int frames = 0;

    for (;;)
    {
        char? tag_res = stream.read_byte();
        if (catch err = tag_res)
        {
            if (err == io::EOF) break;
            return err~;
        }

        switch (tag_res) {
            case 0x2C:
                io::skip(stream, 8)!;
                char lflags = stream.read_byte()!;
                if (lflags & 0x80) io::skip(stream, (sz) (2 << (lflags & 7)) * 3)!;

                stream.read_byte()!; /* lzw_cs */
                int len;
                while ((len = stream.read_byte()!) != 0) io::skip(stream, len)!;
                frames++;
            case 0x21:
                int ext = stream.read_byte()!;
                if (ext == 0xFF) {
                    parse_app_extension(stream, has_loop, loop_count)!;
                } else if (ext == 0xF9) {
                    int len = stream.read_byte()!;

                    if (len == 4) {
                        io::skip(stream, 4)!;
                        while ((len = stream.read_byte()!) != 0) io::skip(stream, len)!;
                    } else if (len > 0) {
                        io::skip(stream, len)!;
                    }
                } else {
                    int len;
                    while ((len = stream.read_byte()!) != 0) io::skip(stream, len)!;
                }
            case 0x3B:
                return frames;
            default:
                return CORRUPT_GIF~;
        }
    }

    return frames;
}

fn char[]? process_raster(Gif *gif, InStream stream) @local
{
    char lzw_cs;
    int len, init_code;
    uint first;
    int codesize, codemask, avail, oldcode, bits, valid_bits, clear, cur;
    char[4096] revbuf;
    int revind;

    lzw_cs = stream.read_byte()!;
    /*
     * GIF89a spec: cs should correspond to number of actual pixel values, but 1-bit
     * images need to signal 2. we don't support literals >8 bits, so legal range is
     * [2,8].
     */
    if (lzw_cs < 2 || lzw_cs > 8) return CORRUPT_GIF~;

    clear = 1 << lzw_cs;
    first = 1;
    codesize = lzw_cs + 1;
    codemask = (1 << codesize) - 1;
    bits = 0;
    valid_bits = 0;

    for (init_code = 0; init_code < clear; init_code++)
    {
        gif.prefix[init_code] = 0;
        gif.suffix[init_code] = (char) init_code;
    }

    avail = clear + 2;
    oldcode = -1;

    len = 0;
    for (;;)
    {
        int code;
        while (valid_bits < codesize)
        {
            if (!len)
            {
                len = stream.read_byte()!;
                if (!len) return gif.out;
            }

            len--;
            bits |= (int) stream.read_byte()! << valid_bits;
            valid_bits += 8;
        }

        code = bits & codemask;
        bits >>= codesize;
        valid_bits -= codesize;

        /* @OPTIMIZE: is there some way we can accelerate the non-clear path? */
        if (code == clear) {
            codesize = lzw_cs + 1;
            codemask = (1 << codesize) - 1;
            avail = clear + 2;
            oldcode = -1;
            first = 0;
        } else if (code == clear + 1) {
            io::skip(stream, len)!;

            while ((len = stream.read_byte()!) > 0) io::skip(stream, len)!;

            return gif.out;
        } else if (code <= avail) {
            if (first) return CORRUPT_GIF~;

            revind = 4096;
            cur = code;

            if (code == avail) {
                if (oldcode < 0) return CORRUPT_GIF~;

                cur = oldcode;

                while (cur >= clear) cur = gif.prefix[cur];

                revbuf[--revind] = (char) cur;
                cur = oldcode;
            }

            for (; cur >= clear; cur = gif.prefix[cur])
            {
                revbuf[--revind] = gif.suffix[cur];
            }

            revbuf[--revind] = (char) cur;

            if (oldcode >= 0)
            {
                gif.prefix[avail] = (ushort) oldcode;
                gif.suffix[avail] = (char) cur;

                if (avail < 4096)
                {
                    avail++;

                    if (avail > codemask && avail < 4096)
                    {
                        codesize++;
                        codemask = (1 << codesize) - 1;
                    }
                }
            }
            oldcode = code;

            for (; revind < 4096 && gif.cur_y < gif.max_y; revind++)
            {
                char col = revbuf[revind];
                if (col != gif.transparent) {
                    char[<3>] c = gif.color_table[col];
                    char *p = &gif.out[gif.cur_x + gif.cur_y];
                    p[0] = c[0];
                    p[1] = c[1];
                    p[2] = c[2];
                    p[3] = 255;
                }
                gif.cur_x += 4;

                if (gif.cur_x >= gif.max_x)
                {
                    gif.cur_x = gif.start_x;
                    gif.cur_y += gif.step;

                    while (gif.cur_y >= gif.max_y && gif.parse > 0)
                    {
                        gif.step = (sz) (1 << gif.parse) * gif.line_size;
                        gif.cur_y = gif.start_y + (gif.step >> 1);
                        gif.parse--;
                    }
                }
            }
        } else {
            return CORRUPT_GIF~;
        }
    }
}

fn void? load_header(Gif *gif, InStream stream, GfxChannel *channel) @local
{
    char version;

    foreach (c : "GIF8") {
        if (stream.read_byte()! != c) return CORRUPT_GIF~;
    }

    version = stream.read_byte()!;
    if (version != '7' && version != '9') return CORRUPT_GIF~;
    if (stream.read_byte()! != 'a') return CORRUPT_GIF~;

    gif.w = io::read_le_ushort(stream)!;
    gif.h = io::read_le_ushort(stream)!;
    gif.flags = stream.read_byte()!;
    gif.bgindex = stream.read_byte()!;
    gif.ratio = stream.read_byte()!;
    gif.transparent = -1;

    if (gif.w > image::MAX_DIMENSIONS || gif.h > image::MAX_DIMENSIONS)
    {
        return image::DIMENSIONS_TOO_LARGE~;
    }

    if (!gif.w || !gif.h) return image::INVALID_DIMENSIONS~;

    if (channel) *channel = RGBA;

    if (gif.flags & 0x80) {
        parse_colortable(stream, &gif.pal, 2 << (gif.flags & 7))!;
    } else {
        gif.bgindex = -1; /* no global color table -> ignore */
    }
}

fn void? parse_colortable(InStream stream, char[<3>][] pal, int nentries)
    @inline
{
    for (int i = 0; i < nentries; i++)
    {
        pal[i][0] = stream.read_byte()!;
        pal[i][1] = stream.read_byte()!;
        pal[i][2] = stream.read_byte()!;
    }
}

fn bool is_gif(InStream stream) @local
{
    foreach (c : "GIF8") {
        if ((stream.read_byte() ?? 0) != c) return false;
    }

    char version = stream.read_byte() ?? 0;
    if (version != '9' && version != '7') return false;

    return (stream.read_byte() ?? 0) == 'a';
}

<*
 @require &stream.seek != null : "Stream has to be seekable"
 @require &stream.cursor != null : "Stream has to support position"
*>
fn bool? test(InStream stream)
{
    sz off = stream.cursor()!;
    defer (void) stream.seek(off);

    return is_gif(stream);
}

/* Animation */
struct GifAnimation (GfxAnimation) @private {
    Allocator alloc;
    InStream stream;
    Gif gif;

   	sz start_cursor;
    int frame_count;
    int loop_count;
    int frame_idx;

    char[] saved;

    bool has_saved;
    bool is_owned_stream;
}

fn GfxAnimFrame? GifAnimation.next(&self) @dynamic
{
    if (self.frame_idx >= self.frame_count) return image::NO_MORE_FRAMES~;

    bool first_frame = self.frame_idx == 0;
    load_next(&self.gif, self.alloc, self.stream, first_frame, &self.saved,
        &self.has_saved)!;

    self.frame_idx++;

    return {
        .frame = (GfxFrame) self.gif.out,
        .show_for = time::ms(self.gif.delay),
    };
}

fn void? GifAnimation.reset(&self) @dynamic
{
    self.stream.seek(self.start_cursor)!;
    self.frame_idx = 0;
    self.has_saved = false;

    self.gif.eflags = 0;
    self.gif.transparent = -1;
    self.gif.delay = 0;
    self.gif.start_x = 0;
    self.gif.start_y = 0;
    self.gif.max_x = 0;
    self.gif.max_y = 0;
    self.gif.color_table = {};

    mem::clear(self.gif.out.ptr, self.gif.out.len);
}

fn void GifAnimation.destroy(&self) @dynamic
{
    if (self.is_owned_stream)
    {
        if (self.stream.type == File::typeid)
        {
            File *f = self.stream.ptr;
            (void) f.close();
        }

        alloc::free(self.alloc, self.stream);
    }

    if (self.saved) alloc::free(self.alloc, self.saved);
    if (self.gif.out) alloc::free(self.alloc, self.gif.out);
    alloc::free(self.alloc, self);
}

fn GfxAnimInfo GifAnimation.details(&self) @dynamic
    => { self.frame_count, self.loop_count };
