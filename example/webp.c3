/* SPDX-License-Identifier: ISC */
module viewer @feat(WEBP) @link("webp", "webpdemux", "webpdecoder");

import std::gfx::image;
import std::io, std::time;
import webp;

excuse {
    CORRUPT_WEBP,
    INTERNAL_WEBP_ERROR
}

struct WebpLoader (GfxLoader) {
    WebPAnimDecoder *decoder;
    WebPAnimInfo info;
}

fn bool? WebpLoader.test(&self, InStream stream) @dynamic
{
    sz off = stream.cursor()!;
    defer (void) stream.seek(off);

    char[64] buffer;
    sz n = io::read_any(stream, &buffer)!;

    WebPBitstreamFeatures features;
    VP8StatusCode res = webp::get_features_internal(&buffer, (usz) n,
        &features, webp::WEBP_DECODER_ABI_VERSION);

    if (res == OK) return true;
    if (res == NOT_ENOUGH_DATA)
    {
        return n >= 12 && buffer[0..3] == "RIFF" && buffer[8..11] == "WEBP";
    }

    return false;
}

fn GfxImage? WebpLoader.load(&self, Allocator alloc, InStream stream, bool manage)
    @dynamic
{
    GfxImage image = {
        .alloc = alloc,
        .type = CUSTOM,
        .channel = RGBA,
        .depth = U8
    };

    char[] full = io::read_fully(alloc, stream)!;
    defer catch alloc::free(alloc, full);

    if (!open(self, full)) return CORRUPT_WEBP~;
    image.width = (int) self.info.canvas_width;
    image.height = (int) self.info.canvas_height;

    sz canvas_size = (sz) image.width * image.height * image.channel.pixel_sz;

    int ms;
    image.data = (GfxFrame) alloc::clone_slice(alloc, next_frame(self.decoder,
        canvas_size, &ms))!;

    if (self.info.frame_count == 1)
    {
        webp::anim_decoder_delete(self.decoder);
        alloc::free(alloc, full);
        *self = {};

        return image;
    }

    /* buffer is used instead */
    if (manage)
    {
        if (stream.type == File::typeid)
        {
            File *f = stream.ptr;
            (void) f.close();
        }

        alloc::free(alloc, stream);
    }

    WebpAnimation *anim = alloc::new_try(alloc, WebpAnimation)!;
    defer catch alloc::free(alloc, anim);

    *anim = {
        .alloc = alloc,
        .decoder = self.decoder,

        .prev_ts = 0,
        .canvas = canvas_size,

        .frame_count = (int) self.info.frame_count,
        .loop_count = (int) self.info.loop_count,

        .buffer = full
    };

    anim.reset()!;
    image.anim = anim;

    /* next instance is going to re-use these fields */
    *self = {};

    return image;
}

struct WebpAnimation (GfxAnimation) @local
{
    Allocator alloc;
    WebPAnimDecoder *decoder;

    int prev_ts;
    sz canvas;

    int frame_count, loop_count;
    char[] buffer;
}

fn GfxAnimFrame? WebpAnimation.next(&self) @dynamic
{
    int ts;
    char[] frame = next_frame(self.decoder, self.canvas, &ts)!;

    defer self.prev_ts = ts;

    return {
        .frame = (GfxFrame) frame,
        .show_for = time::ms((long) ts - self.prev_ts)
    };
}

fn void? WebpAnimation.reset(&self) @dynamic
{
    self.prev_ts = 0;
    webp::anim_decoder_reset(self.decoder);
}

fn void WebpAnimation.destroy(&self) @dynamic
{
    webp::anim_decoder_delete(self.decoder);

    alloc::free(self.alloc, self.buffer);
    alloc::free(self.alloc, self);
}

fn GfxAnimInfo WebpAnimation.details(&self) @dynamic => { self.frame_count, self.loop_count };

fn char[]? next_frame(WebPAnimDecoder *self, sz canvas, int *ms) @local
{
    if (!webp::anim_decoder_has_more_frames(self))
    {
        return image::NO_MORE_FRAMES~;
    }

    char *buf = null;
    int ts = 0;
    if (!webp::anim_decoder_get_next(self, &buf, &ts))
    {
        return webp::anim_decoder_has_more_frames(self) ? INTERNAL_WEBP_ERROR~
            : image::NO_MORE_FRAMES~;
    }

    *ms = ts;
    return buf[:canvas];
}

fn bool open(WebpLoader *self, char[] data) @local
{
    WebPData wdata = { .bytes = data.ptr, .size = data.len };

    WebPAnimDecoderOptions opts;
    if (!webp::anim_decoder_options_init_internal(&opts,
            webp::WEBP_DEMUX_ABI_VERSION)) return false;
    opts.color_mode = RGBA;
    opts.use_threads = 0;

    self.decoder = webp::anim_decoder_new_internal(&wdata, &opts,
        webp::WEBP_DEMUX_ABI_VERSION);
    if (!self.decoder) return false;

    if (!webp::anim_decoder_get_info(self.decoder, &self.info))
    {
        webp::anim_decoder_delete(self.decoder);
        return false;
    }

    return true;
}
