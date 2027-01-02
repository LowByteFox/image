    /* SPDX-License-Identifier: ISC */
module std::gfx::image @private;

import std::math, std::io;

macro bool type_any_of($Type, ...)
{
    $for var $i = 0; $i < $vaarg.len; $i++:
        var $Test = $vaarg[$i];

        $if $Type == $Test:
            return true;
        $endif
    $endfor

    return false;
}

fn void? fast_skip(InStream stream, sz bytes)
{
    char[4096] temp;

    while (bytes)
    {
        sz left = math::min(bytes, temp.len);

        io::read_all(stream, temp[:left])!;
        bytes -= left;
    }
}

fn void vertical_flip(GfxImage *image)
{
    char[2048] temp;
    sz bytes_per_row = (sz) image.width * image.channel.pixel_sz;

    char *bytes = image.data.ptr;

    for (int row = 0; row < (image.height >> 1); row++)
    {
        char *row0 = bytes + row * bytes_per_row;
        char *row1 = bytes + ((sz) image.height - row - 1) * bytes_per_row;

        sz bytes_left = bytes_per_row;
        while (bytes_left)
        {
            sz bytes_copy = math::min(bytes_left, temp.len);

            mem::copy(&temp, row0, bytes_copy);
            mem::copy(row0, row1, bytes_copy);
            mem::copy(row1, &temp, bytes_copy);

            row0 += bytes_copy;
            row1 += bytes_copy;
            bytes_left -= bytes_copy;
        }
    }
}

fn void horizontal_flip(GfxImage *image)
{
    sz bytes_per_row = (sz) image.width * image.channel.pixel_sz;

    for (int i = 0; i < image.height; i++)
    {
        char *row = image.data.ptr + i * bytes_per_row;
        
        for (int j = 0; j < image.width / 2; j++)
        {
            char *p = row + j * image.channel.pixel_sz;
            char *q = row + (image.width - 1 - j) * image.channel.pixel_sz;

            for (int k = 0; k < image.channel.pixel_sz; k++)
            {
                @swap(p[k], q[k]);
            }
        }
    }
}
