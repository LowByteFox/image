/* SPDX-License-Identifier: ISC */
module std::gfx::image::png @private;

import std::gfx::image @public;
import std::io, std::time;

struct PngAnimation (Animation) @private {
    Allocator alloc;
    Info info;
    Png png;

    <* ensure it's heap allocated *>
    InStream stream;

    /* state */
    sz start_cursor, idat_start;
    FrameControl start_fctl, pending_fctl;

    bitstruct : char {
        bool is_apng;
        bool has_pending_fctl;
        bool frame0_is_idat;

        bool is_owned_stream;
    }

    uint num_frames, num_plays;
    uint frame_idx, expected_seq;
    char[] canvas;
}

struct FrameControl @private {
    uint w, h, x, y;
    ushort delay_num, delay_den;
    char dispose_op, blend_op;
}

fn FrameControl? parse_fctl(InStream stream, uint len, uint *expected_seq)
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
    f.dispose_op = stream.read_byte()!;
    f.blend_op = stream.read_byte()!;
    return f;
}

fn NextFrame? PngAnimation.next(&self) @dynamic
{
    if (self.frame_idx >= self.num_frames) return image::NO_MORE_FRAMES~;

    FrameControl cur = self.pending_fctl;
    self.has_pending_fctl = false;
    self.png.idata.len = 0;

    Png *png = &self.png;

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
        case want_type:
            if (chunk.type == png_type('f', 'd', 'A', 'T')) {
                if (chunk.len < 4) return CORRUPT_PNG~;

                uint seq = io::read_be_uint(png.stream)!;
                if (seq != self.expected_seq++) return INVALID_FRAME_SEQUENCE~;
                
                png.idata.append(self.alloc, png.stream, chunk.len - 4)!;
            } else {
                png.idata.append(self.alloc, png.stream, chunk.len)!;
            }
        case png_type('f', 'c', 'T', 'L'):
            self.pending_fctl = parse_fctl(png.stream, chunk.len, &self.expected_seq)!;
            self.has_pending_fctl = true;

            if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
            break LOOP;
        case png_type('I', 'E', 'N', 'D'):
            if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
            break LOOP;
        default:
            if ((chunk.type & (1u << 29)) == 0) return UNKNOWN_PNG_CHUNK~;
            image::fast_skip(png.stream, chunk.len)!;
            break;
        }

        if (!crc.check(io::read_be_uint(original_stream))!) return image::CHECKSUM_FAILED~;
    }

    decode_frame(png, self.alloc, (int) cur.w, (int) cur.h)!;
	sz bpp = (sz) self.info.channel.pixel_sz * self.info.depth.bytes;
	sz dst_stride = (sz) self.info.width * bpp;
	sz src_stride = (sz) cur.w * bpp;
	for (uint row = 0; row < cur.h; row++) {
	    sz dst_off = ((sz) cur.y + row) * dst_stride + (sz) cur.x * bpp;
	    mem::copy(self.canvas.ptr + dst_off, self.png.out.ptr + row * src_stride, src_stride);
	}
    alloc::free(self.alloc, self.png.out);
	self.png.out = {};

	ulong den = cur.delay_den ? cur.delay_den : 100;
	Duration show_for = time::us((long) cur.delay_num * 1_000_000 / (long) den);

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

    self.png.idata.destroy(self.alloc);
    alloc::free(self.alloc, self.canvas);
    alloc::free(self.alloc, self);
}

fn AnimationDetails PngAnimation.details(&self) @dynamic
    => { (int) self.num_frames, (int) self.num_plays };
