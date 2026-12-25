import type { Screen } from './screen';

// Everything the browser shows was painted by the game's own code (see Tools/Web). It comes in packs: a list of what is
// inside, followed by the sheets the pictures are on.

/** Pixels for each game unit in every picture. */
export const density = 2;

/** One texture. It is unpacked when somebody wants it, and can be put to sleep to give its memory back. */
export class Sheet {
  texture: WebGLTexture | null = null;
  private coming: Promise<void> | null = null;
  private round = 0;

  constructor(private readonly bytes: Blob | string, readonly width: number, readonly height: number, readonly tiled = false) { all.add(this); }

  want(): Promise<void> { return this.coming ??= this.unpack(); }

  private async unpack() {
    const round = this.round, blob = typeof this.bytes === 'string' ? await fetched(this.bytes).then(r => r.blob()) : this.bytes;
    const image = await createImageBitmap(blob, { premultiplyAlpha: 'premultiply', colorSpaceConversion: 'none' });
    await turn();
    // It may have been put to sleep in the meantime.
    if (round === this.round) this.texture = screen.upload(image, this.tiled);
    image.close();
  }

  sleep() {
    if (this.texture) screen.free(this.texture);
    this.lost();
  }

  /** The browser took the graphics memory away. */
  lost() { this.texture = null; this.coming = null; this.round += 1; }
}

const all = new Set<Sheet>();
let screen: Screen;
export function unpackOn(s: Screen) {
  screen = s;
  s.onRestored = () => all.forEach(sheet => sheet.lost());
}

// Handing a large picture to the graphics chip takes a few milliseconds, so while a level is running it is one at a time.
const line: (() => void)[] = [];
const turn = () => new Promise<void>(done => line.push(done));
let hurry = true;
/** While a ticket covers the screen nobody sees a long frame. */
export const rush = (on: boolean) => { hurry = on; };
export function serve() {
  const until = performance.now() + (hurry ? 30 : 3);
  do line.shift()?.(); while (line.length && performance.now() < until);
}

/** A part of a sheet. Empty margins are cut off; the picture still counts as large as it was painted. */
export interface Picture {
  sheet: Sheet;
  u0: number; v0: number; u1: number; v1: number;
  /** The part that is left, in units from the lower left corner of the full picture. */
  left: number; bottom: number; w: number; h: number;
  width: number; height: number;
}

function cut(sheet: Sheet, [x, y, w, h, ox, oy, fw, fh]: number[]): Picture {
  return {
    sheet, u0: x / sheet.width, v0: y / sheet.height, u1: (x + w) / sheet.width, v1: (y + h) / sheet.height,
    left: ox / density, bottom: (fh - oy - h) / density, w: w / density, h: h / density, width: fw / density, height: fh / density,
  };
}

/** The part of a picture between two heights, given as shares from its foot. */
export function slice(p: Picture, from: number, to: number): Picture {
  const v = (share: number) => p.v1 + (p.v0 - p.v1) * share;
  return { ...p, v0: v(to), v1: v(from), left: 0, bottom: 0, h: p.h * (to - from), height: p.height * (to - from) };
}

declare const VERSION: string;
export const url = (file: string) => `art/${file}?${VERSION}`;

/** A visitor's connection may stumble: try again a few times before giving up. */
export async function fetched(address: string, priority: RequestPriority = 'auto'): Promise<Response> {
  for (let n = 0; ; n++) {
    try {
      const r = await fetch(address, { priority });
      if (r.ok) return r;
      if (r.status === 404 || n === 4) throw new Error(`${address}: ${r.status}`);
    } catch (e) { if (n === 4) throw e; }
    await new Promise(done => setTimeout(done, 300 * 2 ** n));
  }
}

export interface Contents { [key: string]: unknown }

export class Pack<Data = Contents> {
  readonly sheets: Sheet[];
  readonly pictures = new Map<string, Picture>();

  private constructor(readonly name: string, readonly data: Data & { words?: Record<string, number[]> }, bytes: Uint8Array<ArrayBuffer>, list: number[][], named: Record<string, number[]>) {
    this.sheets = list.map(([at, n, w, h, tiled]) => new Sheet(new Blob([bytes.subarray(at, at + n)], { type: 'image/webp' }), w, h, tiled === 1));
    for (const [key, [sheet, ...place]] of Object.entries(named)) this.pictures.set(key, cut(this.sheets[sheet], place));
  }

  static async load<Data = Contents>(name: string, priority: RequestPriority): Promise<Pack<Data>> {
    const bytes = new Uint8Array(await (await fetched(url(`${name}.pack`), priority)).arrayBuffer());
    const n = new DataView(bytes.buffer).getUint32(0, true), head = JSON.parse(new TextDecoder().decode(bytes.subarray(4, 4 + n)));
    return new Pack(name, head, bytes.subarray(4 + n), head.sheets, head.pictures);
  }

  /** Unpacks every sheet, or those with certain pictures. */
  async want(which?: (key: string) => boolean) {
    const sheets = which ? new Set([...this.pictures].filter(([key]) => which(key)).map(([, p]) => p.sheet)) : this.sheets;
    await Promise.all([...sheets].map(s => s.want()));
  }
  sleep() { this.sheets.forEach(s => s.sleep()); }
}

// MARK: The packs that are open

const loading = new Map<string, Promise<Pack<never>>>(), open = new Map<string, Pack>();

/** Loads a pack, once. Its pictures can be asked for by name from then on. */
export function pack<Data = Contents>(name: string, priority: RequestPriority = 'high'): Promise<Pack<Data>> {
  let p = loading.get(name) as Promise<Pack<Data>> | undefined;
  if (!p) {
    p = Pack.load<Data>(name, priority).then(p => { if (loading.has(name)) open.set(name, p as Pack); return p; });
    loading.set(name, p as Promise<Pack<never>>);
    p.catch(() => loading.delete(name));
  }
  return p;
}

/** Lets go of every pack except these. */
export function keep(names: string[]) {
  for (const name of [...loading.keys()]) {
    if (names.includes(name)) continue;
    open.get(name)?.sheets.forEach(s => { s.sleep(); all.delete(s); });
    open.delete(name);
    loading.delete(name);
  }
}

/** Gives the graphics memory of a pack back; it is unpacked again when it is needed. */
export const rest = (name: string) => open.get(name)?.sleep();

export const missing = new Set<string>();
export function find(key: string): Picture | null {
  for (const p of open.values()) { const found = p.pictures.get(key); if (found) return found; }
  if (!missing.has(key)) { missing.add(key); console.warn('no picture:', key); }
  return null;
}
export function measure(key: string): number[] | null {
  for (const p of open.values()) { const found = p.data.words?.[key]; if (found) return found; }
  return null;
}

/** All of a sheet as one picture. */
export const whole = (s: Sheet) => cut(s, [0, 0, s.width, s.height, 0, 0, s.width, s.height]);

/** A large picture in a file of its own. Whoever asks for it lets go of it again. */
export const single = (file: string, width: number, height: number) => whole(new Sheet(url(file), width * density, height * density));
export function drop(p: Picture) { p.sheet.sleep(); all.delete(p.sheet); }

/** Sends for something that will be needed soon. */
export function ahead(name: string) {
  if (!name.includes('.')) void pack(name, 'low').catch(() => {});
  else if (!sent.has(name)) { sent.add(name); void fetched(url(name), 'low').then(r => r.arrayBuffer()).catch(() => sent.delete(name)); }
}
const sent = new Set<string>();
