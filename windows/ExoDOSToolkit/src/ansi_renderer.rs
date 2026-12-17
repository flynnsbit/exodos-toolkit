//! Pixel-perfect 80x25 IBM VGA 8x16 CP437 + iCE Color ANSI renderer in pure Rust.
//! Produces a razor-sharp 640x400 RGBA image identical to macOS `AnsiPreview.swift`.

use crate::vga_font::VGA_FONT_8X16;
use eframe::egui::ColorImage;

const VGA_PALETTE: [(u8, u8, u8); 16] = [
    (0x00, 0x00, 0x00), // 0  Black
    (0x00, 0x00, 0xAA), // 1  Blue
    (0x00, 0xAA, 0x00), // 2  Green
    (0x00, 0xAA, 0xAA), // 3  Cyan
    (0xAA, 0x00, 0x00), // 4  Red
    (0xAA, 0x00, 0xAA), // 5  Magenta
    (0xAA, 0x55, 0x00), // 6  Brown
    (0xAA, 0xAA, 0xAA), // 7  Light Gray
    (0x55, 0x55, 0x55), // 8  Dark Gray
    (0x55, 0x55, 0xFF), // 9  Bright Blue
    (0x55, 0xFF, 0x55), // 10 Bright Green
    (0x55, 0xFF, 0xFF), // 11 Bright Cyan
    (0xFF, 0x55, 0x55), // 12 Bright Red
    (0xFF, 0x55, 0xFF), // 13 Bright Magenta
    (0xFF, 0xFF, 0x55), // 14 Yellow
    (0xFF, 0xFF, 0xFF), // 15 White
];

const ANSI_TO_DOS: [u8; 8] = [0, 4, 2, 6, 1, 5, 3, 7];

pub fn render_ansi(ansi_data: &[u8], columns: usize, rows: usize) -> ColorImage {
    let total_cells = columns * rows;
    let mut chars = vec![0x20u8; total_cells];
    let mut attrs = vec![0x07u8; total_cells];

    let mut col: usize = 0;
    let mut row: usize = 0;
    let mut fg: u8 = 7;
    let mut bg: u8 = 0;
    let mut bold: u8 = 0;
    let mut ice: u8 = 0;

    let current_attr = |fg: u8, bg: u8, bold: u8, ice: u8| -> u8 {
        ((bg | ice) << 4) | (fg | bold)
    };

    let mut i = 0;
    let n = ansi_data.len();

    while i < n {
        let b = ansi_data[i];
        i += 1;
        if b == 0x1A {
            break; // SAUCE / DOS EOF
        }
        if b == 0x1B {
            if i < n && ansi_data[i] == b'[' {
                i += 1;
                let mut params: Vec<usize> = Vec::new();
                let mut cur_val: usize = 0;
                let mut has_digit = false;
                let mut private_prefix = false;
                if i < n && ansi_data[i] == b'?' {
                    private_prefix = true;
                    i += 1;
                }
                while i < n {
                    let c = ansi_data[i];
                    i += 1;
                    if c.is_ascii_digit() {
                        cur_val = cur_val.saturating_mul(10).saturating_add((c - b'0') as usize);
                        has_digit = true;
                    } else if c == b';' {
                        params.push(if has_digit { cur_val } else { 0 });
                        cur_val = 0;
                        has_digit = false;
                    } else {
                        if has_digit || !params.is_empty() {
                            params.push(if has_digit { cur_val } else { 0 });
                        }
                        if !private_prefix {
                            match c {
                                b'm' => {
                                    let codes: &[usize] = if params.is_empty() { &[0] } else { &params };
                                    for &code in codes {
                                        match code {
                                            0 => {
                                                fg = 7;
                                                bg = 0;
                                                bold = 0;
                                                ice = 0;
                                            }
                                            1 => bold = 8,
                                            5 => ice = 8,
                                            22 => bold = 0,
                                            25 => ice = 0,
                                            30..=37 => fg = ANSI_TO_DOS[code - 30],
                                            40..=47 => bg = ANSI_TO_DOS[code - 40],
                                            _ => {}
                                        }
                                    }
                                }
                                b'J' => {
                                    if params.first().copied() == Some(2) {
                                        let a = current_attr(fg, bg, bold, ice);
                                        chars.fill(0x20);
                                        attrs.fill(a);
                                        col = 0;
                                        row = 0;
                                    }
                                }
                                b'H' | b'f' => {
                                    let r = params.first().copied().unwrap_or(1).max(1) - 1;
                                    let c_pos = params.get(1).copied().unwrap_or(1).max(1) - 1;
                                    row = r.min(rows.saturating_sub(1));
                                    col = c_pos.min(columns.saturating_sub(1));
                                }
                                _ => {}
                            }
                        }
                        break;
                    }
                }
            }
            continue;
        }

        if b == 0x0D {
            col = 0;
            continue;
        }
        if b == 0x0A {
            row += 1;
            if row >= rows {
                break;
            }
            continue;
        }

        if row >= rows {
            break;
        }
        let cell_idx = row * columns + col;
        chars[cell_idx] = b;
        attrs[cell_idx] = current_attr(fg, bg, bold, ice);

        col += 1;
        if col >= columns {
            col = 0;
            row += 1;
        }
    }

    let width = columns * 8;
    let height = rows * 16;
    let mut rgba = vec![0xFFu8; width * height * 4];

    for r in 0..rows {
        for c in 0..columns {
            let idx = r * columns + c;
            let ch = chars[idx] as usize;
            let attr = attrs[idx];
            let fg_rgb = VGA_PALETTE[(attr & 0x0F) as usize];
            let bg_rgb = VGA_PALETTE[((attr >> 4) & 0x0F) as usize];
            let glyph_base = ch * 16;

            let px_x = c * 8;
            let px_y = r * 16;
            for gy in 0..16 {
                let bits = VGA_FONT_8X16[glyph_base + gy];
                let mut offset = ((px_y + gy) * width + px_x) * 4;
                for gx in 0..8 {
                    let on = (bits & (0x80 >> gx)) != 0;
                    let rgb = if on { fg_rgb } else { bg_rgb };
                    rgba[offset] = rgb.0;
                    rgba[offset + 1] = rgb.1;
                    rgba[offset + 2] = rgb.2;
                    rgba[offset + 3] = 0xFF;
                    offset += 4;
                }
            }
        }
    }

    ColorImage::from_rgba_unmultiplied([width, height], &rgba)
}
