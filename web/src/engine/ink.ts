/** A flat poster colour. */
export interface Ink { r: number; g: number; b: number; a: number }
export interface Tone { dark: Ink; light: Ink }

export const ink = (hex: number, a = 1): Ink => ({ r: (hex >> 16 & 255) / 255, g: (hex >> 8 & 255) / 255, b: (hex & 255) / 255, a });
export const inkOf = (list: number[]): Ink => ({ r: list[0], g: list[1], b: list[2], a: list[3] });
export const tone = (dark: number, light: number): Tone => ({ dark: ink(dark), light: ink(light) });

export function mixed(c: Ink, o: Ink, t: number): Ink {
  return { r: c.r + (o.r - c.r) * t, g: c.g + (o.g - c.g) * t, b: c.b + (o.b - c.b) * t, a: c.a + (o.a - c.a) * t };
}

export const night = ink(0x10182f), paper = ink(0xfff6dc), navy = ink(0x17264a), clear: Ink = { r: 0, g: 0, b: 0, a: 0 };

/** A number the way Swift writes it. The names of the pictures are full of them. */
export const d = (v: number) => Number.isInteger(v) ? `${v}.0` : `${v}`;
