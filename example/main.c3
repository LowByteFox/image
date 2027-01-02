/* SPDX-License-Identifier: ISC */
module viewer;
<* Enables WEBP support *>
$featdef WEBP;

import std::io, std::os, std::time, std::thread, std::math;
import std::gfx;

GfxWindow *win;
char[<4>][] bgbuffer;
GfxSurface bgsurface;
bool dirty;
GfxImage image;

GfxFrame current_frame;
Clock anim_clock;
NanoDuration anim_elapsed;
NanoDuration anim_delay;
int anim_loops;
bool anim_started;
bool anim_done;

fn int main(String[] args)
{
    $if $feat(WEBP):
        WebpLoader webp;

        image::set_loaders({
            &webp
        });
    $endif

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
    image = image::load(mem, args[0])!!;
    defer image.destroy();
    current_frame = (GfxFrame) image.data;

    io::printfn("Image Info:");
    io::printfn("type          = %s", image.type);
    io::printfn("channel       = %s", image.channel);
    io::printfn("depth         = %s", image.depth);
    io::printfn("width         = %d", image.width);
    io::printfn("height        = %d", image.height);
    io::printfn("is_hdr        = %s", image.is_hdr);
    io::printfn("is_iphone_png = %s", image.is_iphone_png);
    io::printfn("is_animated   = %s", image.anim != null);

    if (image.anim)
    {
        GfxAnimInfo details = image.anim.details();
        io::printfn("frame_count   = %s", details.frame_count);
        io::printfn("loop_count    = %s", details.loop_count);
    }

    if (print_info) return 0;

    gfx::init("C3 Image Viewer", {})!!;
    defer gfx::finalize();

    win = gfx::create_window("Image Viewer", 0, 0, 512, 512, {
        .center = true,
        .floating = true,
        .transparent = transparency
    })!!;
    defer win.destroy();

    win.set_repaint_callback(fn (w, r) {
        if (bgsurface.data) w.blit_surface_rect(&bgsurface, r);
    });

    Clock clock = clock::now();
    NanoDuration frame = time::ms(16).to_nano();
    while (!win.should_close()) {
        clock.mark();
        handle_events()!!;

        if (update_animation()) dirty = true;

        /* draw image */
        if (dirty) {
            GfxFrame pixels = current_frame;

            for (int y = 0; y < image.info.height; y++) {
                for (int x = 0; x < image.info.width; x++) {
                    int idx = (y * image.info.width) + x;

                    switch (image.channel) {
                    case GRAY:
                        Gray8[] gray8 = pixels.as(Gray8);
                        draw_pixel(x, y, {
                            gray8[idx],
                            gray8[idx],
                            gray8[idx],
                            0xFF,
                        });
                    case GRAY_ALPHA:
                        GrayAlpha8[] gray_alpha8 = pixels.as(GrayAlpha8);
                        draw_pixel(x, y, {
                            gray_alpha8[idx][0],
                            gray_alpha8[idx][0],
                            gray_alpha8[idx][0],
                            gray_alpha8[idx][1],
                        });
                    case RGB:
                        Rgb8[] rgb8 = pixels.as(Rgb8);
                        draw_pixel(x, y, {
                            rgb8[idx][0],
                            rgb8[idx][1],
                            rgb8[idx][2],
                            0xFF,
                        });
                    case RGBA:
                        if (image.depth == U8) {
                            Rgba8[] rgba8 = pixels.as(Rgba8);
                            draw_pixel(x, y, {
                                rgba8[idx][0],
                                rgba8[idx][1],
                                rgba8[idx][2],
                                rgba8[idx][3],
                            });
                        } else if (image.depth == U16) {
                            Rgba16[] rgba16 = pixels.as(Rgba16);
                            draw_pixel(x, y, {
                                (char) (rgba16[idx][0] & 0xFF),
                                (char) (rgba16[idx][1] & 0xFF),
                                (char) (rgba16[idx][2] & 0xFF),
                                (char) (rgba16[idx][3] & 0xFF),
                            });
                        }
                    default:
                        break;
                    }
                }
            }
            /* copy image */
            win.blit_surface_rect(&bgsurface, { 0, 0, image.width, image.height });
            dirty = false;
        }

        NanoDuration spent = clock.to_now();
        if (spent < frame) thread::sleep_ns(frame - spent);
    }

    return 0;
}

fn bool update_animation()
{
    if (!image.anim || anim_done) return false;

    if (!anim_started)
    {
        anim_started = true;
        anim_clock = clock::now();
        return step_animation();
    }

    anim_elapsed += anim_clock.mark();
    if (anim_elapsed < anim_delay) return false;

    bool updated = false;
    while (anim_elapsed >= anim_delay && !anim_done)
    {
        anim_elapsed -= anim_delay;
        if (!step_animation()) break;
        updated = true;
        if (anim_delay <= (NanoDuration) 0)
        {
            anim_elapsed = (NanoDuration) 0;
            break;
        }
    }
    return updated;
}

fn bool step_animation()
{
    GfxAnimation anim = image.anim;

    GfxAnimFrame? res = anim.next();
    if (catch err = res)
    {
        if (err != image::NO_MORE_FRAMES)
        {
            anim_done = true;
            return false;
        }

        GfxAnimInfo details = anim.details();
        anim_loops++;
        if (details.loop_count > 0 && anim_loops >= details.loop_count)
        {
            anim_done = true;
            return false;
        }

        if (catch anim.reset())
        {
            anim_done = true;
            return false;
        }
        res = anim.next();
    }

    if (try next = res)
    {
        current_frame = next.frame;
        anim_delay = next.show_for.to_nano();
        return true;
    }

    anim_done = true;
    return false;
}

fn void draw_pixel(int x, int y, char[<4>] color) @inline
{
    int idx = (y * bgsurface.size.x) + x;
    if (idx >= bgbuffer.len) return;

    uint a = color[3];
    bgbuffer[idx] = {
        (char) (((uint) color[0] * a + 127) / 255),
        (char) (((uint) color[1] * a + 127) / 255),
        (char) (((uint) color[2] * a + 127) / 255),
        (char) a,
    };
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
    int w = math::next_power_of_2(bounds.width);
    int h = math::next_power_of_2(bounds.height);

    if (w != bgsurface.size.x || h != bgsurface.size.y) {
        if (bgbuffer) free(bgbuffer);

        bgbuffer = mem::new_array(char[<4>], (sz) w * h);

        bgsurface.release();
        bgsurface.init(bgbuffer.ptr, w, h, RGBA8, win)!;

        win.blit_surface(&bgsurface);
        dirty = true;
    }
}

struct Supported {
    String name;
    String desc;
}

const Supported[] SUPPORTED = {
    { ".bmp       ", "Windows Bitmap" },
    { ".tga       ", "Truevision TGA" },
    { ".png       ", "Portable Network Graphics" },
    { ".apng      ", "Animated Portable Network Graphics" },
    { ".gif       ", "Graphics Interchange Format" },
    { ".jpeg, .jpg", "Joint Photographic Experts Group" },
    { ".qoi       ", "Quite OK Image Format" },
    { ".pbm, .pgm,", "Netpbm" },
    { ".ppm, .pnm,", "" },
    { ".pam       ", "" },
    /* niche */
    { ".ff        ", "Suckless Farbfeld" },
} +++ ($feat(WEBP) ?
    (Supported[]) {{".webp       ", "Web Picture"}} :
    {});

fn void usage(String program) @local @noreturn
{
    io::eprintfn("usage: %s [-ti] image", program);
    io::eprintfn("options:");
    io::eprintfn("  -t\t\tEnable background transparency");
    io::eprintfn("  -i\t\tDisplay image info only");
    io::eprintfn("supported formats:");

    foreach (s : SUPPORTED)
    {
        io::eprintfn("  %s\t%s", s.name, s.desc);
    }
    os::exit(1);
}
