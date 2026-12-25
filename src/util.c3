/* SPDX-License-Identifier: ISC */
module std::gfx::image @private;

fn void vertical_flip(Image *image)
{
    char[2048] temp;
    const TEMP_SIZE = $Typeof(temp)::size;

    sz bytes_per_row = (sz) image.width * image.channel.pixel_sz;

    char *bytes = image.raw.ptr;

    for (int row = 0; row < (image.height >> 1); row++)
    {
        char *row0 = bytes + row * bytes_per_row;
        char *row1 = bytes + ((sz) image.height - row - 1) * bytes_per_row;

        sz bytes_left = bytes_per_row;
        while (bytes_left)
        {
            sz bytes_copy = (bytes_left < TEMP_SIZE) ? bytes_left : TEMP_SIZE;

            mem::copy(&temp, row0, bytes_copy);
            mem::copy(row0, row1, bytes_copy);
            mem::copy(row1, &temp, bytes_copy);

            row0 += bytes_copy;
            row1 += bytes_copy;
            bytes_left -= bytes_copy;
        }
    }
}
