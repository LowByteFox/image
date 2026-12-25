/* SPDX-License-Identifier: ISC */
module viewer;

import std::io, std::os, std::time, std::thread, std::math;
import std::gfx;

GfxWindow *win;
char[<4>][] bgbuffer;
GfxSurface bgsurface;
bool dirty;
Image image;

fn int main(String[] args)
{
    String prog = args[0].file_tbasename() ?? args[0];

    bool print_info;
    bool transparency;
    args = args[1..];

    while (args.len > 1) {
        String arg = args[0];
        
        if (arg[0] != '-') break;

        switch (arg[1..]) {
        case "t":
            transparency = true;
        case "i":
            print_info = true;
        case "h":
            usage(prog);
        }

        args = args[1..];
    }

    if (args.len == 0) usage(prog);
    image = bmp::read(mem, args[0])!!;

    io::printfn("Image Info:");
    io::printfn("type          = %s", image.info.type);
    io::printfn("channel       = %s", image.info.channel);
    io::printfn("width         = %d", image.info.width);
    io::printfn("is_16_bit     = %s", image.info.is_16_bit);
    io::printfn("is_hdr        = %s", image.info.is_hdr);
    io::printfn("is_iphone_png = %s", image.info.is_iphone_png);

    if (print_info) return 0;

    gfx::init("C3 Image Viewer", {})!!;
    defer gfx::finalize();

    win = gfx::create_window("Image Viewer", 0, 0, 512, 512, {
        .center = true,
        .floating = true,
        .transparent = transparency
    })!!;
    defer win.destroy();

    win.set_repaint_callback(fn (w, _r) {
        if (bgsurface.data) w.blit_surface(&bgsurface);
    });

    Clock clock = clock::now();
    NanoDuration frame = time::ms(16).to_nano();
    while (!win.should_close()) {
        clock.mark();
        handle_events()!!;

        /* draw image */
        if (dirty) {
            for (int y = 0; y < image.info.height; y++) {
                for (int x = 0; x < image.info.width; x++) {
                    int idx = (y * image.info.width) + x;

                    switch (image.info.channel) {
                    case GRAY:
                        draw_pixel(x, y, {
                            image.pixels.gray[idx],
                            image.pixels.gray[idx],
                            image.pixels.gray[idx],
                            0xFF,
                        });
                    case GRAY_ALPHA:
                        draw_pixel(x, y, {
                            image.pixels.gray_alpha[idx][0],
                            image.pixels.gray_alpha[idx][0],
                            image.pixels.gray_alpha[idx][0],
                            image.pixels.gray_alpha[idx][1],
                        });
                    case RGB:
                        draw_pixel(x, y, {
                            image.pixels.rgb[idx][0],
                            image.pixels.rgb[idx][1],
                            image.pixels.rgb[idx][2],
                            0xFF,
                        });
                    case RGBA:
                        draw_pixel(x, y, {
                            image.pixels.rgba[idx][0],
                            image.pixels.rgba[idx][1],
                            image.pixels.rgba[idx][2],
                            image.pixels.rgba[idx][3],
                        });
                    default:
                        break;
                    }
                }
            }
            /* copy image */
            win.blit_surface(&bgsurface);
            dirty = false;
        }

        NanoDuration spent = clock.to_now();
        if (spent < frame) thread::sleep_ns(frame - spent);
    }

    return 0;
}

fn void draw_pixel(int x, int y, char[<4>] color) @inline
{
    int idx = (y * bgsurface.size.x) + x;
    if (idx >= bgbuffer.len) return;

    bgbuffer[idx] = color;
}

fn void? handle_events()
{
    while (try ev = gfx::poll(win)) {
        switch (ev.type) {
        case WINDOW_RESIZED:
            grow_buffer(ev.update.bounds) @inline!;
        default:
            break;
        }
    }
}

fn void? grow_buffer(GfxRect bounds)
{
    int w = next_pow_2(bounds.width);
    int h = next_pow_2(bounds.height);

    if (w != bgsurface.size.x || h != bgsurface.size.y) {
        if (bgbuffer) free(bgbuffer);

        bgbuffer = mem::new_array(char[<4>], (sz) w * h);
        mem::set(bgbuffer, 0x00, bgbuffer.len * 4);

        bgsurface.release();
        bgsurface.init(bgbuffer.ptr, w, h, RGBA8, win)!;
        dirty = true;
    }
}

<*
 @ensure in <= 1073741824 : "number too big, causes overflow"
*>
fn int next_pow_2(int in)
{
    in--;

    in |= in >> 1;
    in |= in >> 2;
    in |= in >> 4;
    in |= in >> 8;
    in |= in >> 16;

    return in + 1;
}

fn void usage(String program) @local @noreturn
{
    io::eprintfn("usage: %s image", program);
    os::exit(1);
}
