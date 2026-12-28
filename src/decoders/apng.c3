/* SPDX-License-Identifier: ISC */
module std::gfx::image::png @private;

import std::gfx::image @public;
import std::io, std::time;

constset DisposeOp : char {
    NONE = 0,
    BACKGROUND = 1,
    PREVIOUS = 2
}

constset BlendOp : char {
    SOURCE = 0,
    OVER = 1
}

struct PngAnimation (Animation) @private {
    Allocator alloc;
    Info info;
    Png png;

    <* ensure it's heap allocated *>
    InStream stream;

    /* state */
    sz start_cursor, idat_start;
    FrameControl start_fctl, pending_fctl, prev_fctl;

    bitstruct : char {
        bool is_apng;
        bool has_pending_fctl;
        bool frame0_is_idat;
        bool has_prev;

        bool is_owned_stream;
    }

    uint num_frames, num_plays;
    uint frame_idx, expected_seq;
    char[] canvas, prev_backup;
}

struct FrameControl @private {
    uint w, h, x, y;
    ushort delay_num, delay_den;
    DisposeOp dispose_op;
    BlendOp blend_op;
}

fn FrameControl? parse_fctl(InStream stream, uint len, uint *expected_seq,
    int canvas_w, int canvas_h)
    @private
{
    if (len != 26) return CORRUPT_PNG~;

    uint seq = io::read_be_uint(stream)!;
    if (seq != (*expected_seq)++) return CORRUPT_PNG~;

    FrameControl f;
    f.w = io::read_be_uint(stream)!;
    f.h = io::read_be_uint(stream)!;
    f.x = io::read_be_uint(stream)!;
    f.y = io::read_be_uint(stream)!;
    f.delay_num = io::read_be_ushort(stream)!;
    f.delay_den = io::read_be_ushort(stream)!;
    f.dispose_op = (DisposeOp) stream.read_byte()!;
    f.blend_op = (BlendOp) stream.read_byte()!;

    if ((char) f.dispose_op > 2 || (char) f.blend_op > 1) return CORRUPT_PNG~;
    if (f.w == 0 || f.h == 0) return image::INVALID_DIMENSIONS~;

    uint end_x = f.x.overflow_add(f.w) ?? CORRUPT_PNG~!;
    uint end_y = f.y.overflow_add(f.h) ?? CORRUPT_PNG~!;
    if (end_x > (uint) canvas_w || end_y > (uint) canvas_h) return CORRUPT_PNG~;

    return f;
}

enum FrameReadState {
    WAIT_DATA,
    IN_DATA,
    AFTER_DATA
}

fn NextFrame? PngAnimation.next(&self) @dynamic
{
    if (self.frame_idx >= self.num_frames) return image::NO_MORE_FRAMES~;
    if (!self.has_pending_fctl) return image::INVALID_FRAME~;

    FrameControl cur = self.pending_fctl;
    self.has_pending_fctl = false;
    self.png.idata.len = 0;

    Png *png = &self.png;
    FrameReadState state = WAIT_DATA;

    for LOOP: (;;)
    {
        PngChunk chunk;
        chunk.len = io::read_be_uint(png.stream)!;
        InStream original_stream = png.stream;

        CrcStream crc;
        crc.init(png.stream);

        png.stream = &crc;
        defer png.stream = original_stream;

        chunk.type = io::read_be_uint(png.stream)!;

        uint want_type = (self.frame_idx == 0 && self.frame0_is_idat) ?
            png_type('I', 'D', 'A', 'T') : png_type('f', 'd', 'A', 'T');
        switch (chunk.type) {
        case png_type('I', 'D', 'A', 'T'):
            if (want_type != png_type('I', 'D', 'A', 'T') || state == AFTER_DATA) return CORRUPT_PNG~;
            png.idata.append(self.alloc, png.stream, chunk.len)!;
            state = IN_DATA;
        case png_type('f', 'd', 'A', 'T'):
            if (want_type != png_type('f', 'd', 'A', 'T') || state == AFTER_DATA) return CORRUPT_PNG~;
            if (chunk.len < 4) return CORRUPT_PNG~;
            uint seq = io::read_be_uint(png.stream)!;
            if (seq != self.expected_seq++) return INVALID_FRAME_SEQUENCE~;
            png.idata.append(self.alloc, png.stream, chunk.len - 4)!;
            state = IN_DATA;
        case png_type('a', 'c', 'T', 'L'):
        case png_type('t', 'R', 'N', 'S'):
            return CORRUPT_PNG~;
        case png_type('f', 'c', 'T', 'L'):
            if (state == WAIT_DATA) return image::INVALID_FRAME~;
            if (self.frame_idx + 1 >= self.num_frames) return CORRUPT_PNG~;

            self.pending_fctl = parse_fctl(png.stream, chunk.len, &self.expected_seq,
                png.info.width, png.info.height)!;
            self.has_pending_fctl = true;

            if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
            break LOOP;
        case png_type('I', 'E', 'N', 'D'):
            if (state == WAIT_DATA) return image::INVALID_FRAME~;
            if (chunk.len != 0) return CORRUPT_PNG~;
            if (self.frame_idx + 1 != self.num_frames) return CORRUPT_PNG~;

            if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
            break LOOP;
        default:
            if ((chunk.type & (1u << 29)) == 0) return UNKNOWN_PNG_CHUNK~;

            if (state == IN_DATA) state = AFTER_DATA;
            image::fast_skip(png.stream, chunk.len)!;
            break;
        }

        if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
    }

    decode_frame(png, self.alloc, (int) cur.w, (int) cur.h)!;
    defer catch {
        if (png.out) 
        {
            alloc::free(self.alloc, png.out);
            png.out = {};
        }
    }


	sz bpp = (sz) self.info.channel.pixel_sz * self.info.depth.bytes;
	sz dst_stride = (sz) self.info.width * bpp;
	sz src_stride = (sz) cur.w * bpp;

    if (self.has_prev)
    {
        switch (self.prev_fctl.dispose_op){ 
        case NONE:
            break;
        case BACKGROUND:
            for (uint row = 0; row < self.prev_fctl.h; row++) {
                sz off = ((sz) self.prev_fctl.y + row) * dst_stride + (sz) self.prev_fctl.x * bpp;
                mem::clear(self.canvas.ptr + off, (sz) self.prev_fctl.w * bpp);
            }
        case PREVIOUS:
            for (uint row = 0; row < self.prev_fctl.h; row++) {
                sz off = ((sz) self.prev_fctl.y + row) * dst_stride + (sz) self.prev_fctl.x * bpp;
                mem::copy(self.canvas.ptr + off, self.prev_backup.ptr + off, (sz) self.prev_fctl.w * bpp);
            }
        }
    }

    /* Per APNG spec: DISPOSE_OP_PREVIOUS on frame 0 acts as DISPOSE_OP_BACKGROUND */
    if (self.frame_idx == 0 && cur.dispose_op == PREVIOUS) {
        cur.dispose_op = BACKGROUND;
    }

    if (cur.dispose_op == PREVIOUS) {
        if (!self.prev_backup)
        {
            self.prev_backup = alloc::new_array_try(self.alloc, char, self.canvas.len)!;
        }

        for (uint row = 0; row < cur.h; row++) {
            sz off = ((sz) cur.y + row) * dst_stride + (sz) cur.x * bpp;
            mem::copy(self.prev_backup.ptr + off, self.canvas.ptr + off, (sz) cur.w * bpp);
        }
    }

    bool has_alpha = self.info.channel == GRAY_ALPHA || self.info.channel == RGBA;
	for (uint row = 0; row < cur.h; row++) {
        char *dst_row = self.canvas.ptr + ((sz) cur.y + row) * dst_stride + (sz) cur.x * bpp;
        char *src_row = self.png.out.ptr + row * src_stride;

        if (cur.blend_op == OVER && has_alpha) {
            if (self.info.depth == U16) {
                blend_over_u16((ushort*) dst_row, (ushort*) src_row, cur.w, self.info.channel.pixel_sz);
            } else {
                blend_over_u8(dst_row, src_row, cur.w, self.info.channel.pixel_sz);
            }
        } else {
            mem::copy(dst_row, src_row, src_stride);
        }
	}
    
    alloc::free(self.alloc, self.png.out);
	self.png.out = {};

	ulong den = cur.delay_den ? cur.delay_den : 100;
	Duration show_for = time::us((long) cur.delay_num * 1_000_000 / (long) den);

    self.prev_fctl = cur;
    self.has_prev = true;

    self.frame_idx++;

    return {
        .frame = { .raw = self.canvas }, .show_for = show_for
    };
}

fn void? PngAnimation.reset(&self) @dynamic
{
    self.png.stream.seek(self.start_cursor)!;
    self.pending_fctl = self.start_fctl;
    self.has_pending_fctl = true;
    self.expected_seq = 1;
    self.frame_idx = 0;
    self.has_prev = false;
    mem::clear(self.canvas.ptr, self.canvas.len);
}

fn void PngAnimation.destroy(&self) @dynamic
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

    if (self.prev_backup) alloc::free(self.alloc, self.prev_backup);

    self.png.idata.destroy(self.alloc);
    alloc::free(self.alloc, self.canvas);
    alloc::free(self.alloc, self);
}

fn AnimationDetails PngAnimation.details(&self) @dynamic
    => { (int) self.num_frames, (int) self.num_plays };

fn void blend_over_u8(char *dst, char *src, uint w, int pixel_sz) @local
{
    int color_ch = pixel_sz - 1;
    for (uint x = 0; x < w; x++, dst += pixel_sz, src += pixel_sz)
    {
        uint sa = src[color_ch];
        if (sa == 0) continue;

        uint da = dst[color_ch];
        if (sa == 255 || da == 0)
        {
            mem::copy(dst, src, pixel_sz);
            continue;
        }

        uint t = da * (255 - sa);
        uint out_a_scaled = sa * 255 + t; // exact 255^2 * alpha_out
        for (int c = 0; c < color_ch; c++)
        {
            dst[c] = (char) (((uint) src[c] * 255 * sa + (uint) dst[c] * t + out_a_scaled / 2) / out_a_scaled);
        }
        dst[color_ch] = (char) ((out_a_scaled + 127) / 255);
    }
}

fn void blend_over_u16(ushort *dst, ushort *src, uint w, int pixel_sz) @local
{
    int color_ch = pixel_sz - 1;
    for (uint x = 0; x < w; x++, dst += pixel_sz, src += pixel_sz)
    {
        ulong sa = src[color_ch];
        if (sa == 0) continue;

        ulong da = dst[color_ch];
        if (sa == 65535 || da == 0)
        {
            mem::copy(dst, src, (sz) pixel_sz * 2);
            continue;
        }

        ulong t = da * (65535 - sa);
        ulong out_a_scaled = sa * 65535 + t;
        for (int c = 0; c < color_ch; c++)
        {
            dst[c] = (ushort) (((ulong) src[c] * 65535 * sa + (ulong) dst[c] * t + out_a_scaled / 2) / out_a_scaled);
        }
        dst[color_ch] = (ushort) ((out_a_scaled + 32767) / 65535);
    }
}
