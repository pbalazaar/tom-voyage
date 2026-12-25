import type { Mood, Realm } from '../levels';
import { progress } from '../progress';
import { canBuzz, controls } from './controls';
import { fetched, url } from './pictures';

export type Effect = 'jump' | 'airJump' | 'stomp' | 'spring' | 'grab' | 'hurt' | 'lost' | 'landSand' | 'landStone' | 'landLeaf' | 'landSnow' | 'landIce' | 'landWood'
  | 'coin' | 'star' | 'heart' | 'flag' | 'key' | 'win' | 'ray' | 'splash' | 'stroke' | 'breath' | 'crack' | 'iceCrack' | 'crumble' | 'shatter' | 'sizzle' | 'rumble'
  | 'honk' | 'spit' | 'clang' | 'turn' | 'depart' | 'gate' | 'fan' | 'rise' | 'slam' | 'hit' | 'tick' | 'select' | 'stamp' | 'shine';

/** The take to play now. Coins in a row climb a scale; everything else is left to chance, but no take comes twice running. */
function next(e: Effect, of: number, last: { at: number; take: number } | undefined, now: number): number {
  if (of < 2) return 0;
  if (e === 'coin') return !last || now - last.at > 1.2 ? 0 : last.take + 1 < of ? last.take + 1 : of - 3;
  return last ? (last.take + 1 + Math.floor(Math.random() * (of - 1))) % of : Math.floor(Math.random() * of);
}

/** The band's programme, as in `TomVoyage/Audio/Tunes.swift`. */
function tuneFor(realm: Realm, mood: Mood): string {
  switch (`${realm} ${mood}`) {
    case 'coral day': return 'entertainer';
    case 'coral dusk': return 'solace';
    case 'coral night': return 'bethena';
    case 'coral cave': case 'mist cave': return 'gymnopedie-1';
    case 'ember cave': return 'trolls';
    case 'ember dusk': return 'pineapple';
    case 'mist dusk': return 'gymnopedie-3';
    case 'mist night': case 'hush night': case 'sol night': return 'clair';
    case 'hush cave': return 'soldiers';
    case 'hush dusk': return 'january';
    case 'sol cave': return 'king';
  }
  return { coral: 'entertainer', ember: 'maple', mist: 'arabesque', hush: 'polka', sol: 'anitra', palace: 'king' }[realm];
}

/** The effects and the band. A browser keeps quiet until the page has been touched for the first time. */
class Sound {
  private ctx: AudioContext | null = null;
  private master!: GainNode;
  private readonly effects = new Map<Effect, { sound: AudioBuffer; from: number }[]>();
  private readonly last = new Map<Effect, { at: number; take: number }>();
  private long: Record<string, number> = {};
  private readonly tunes = new Map<string, Promise<AudioBuffer>>();
  private wanted: string | null = null;
  private playing: { name: string; band: AudioBufferSourceNode; volume: GainNode } | null = null;
  private pack: Promise<ArrayBuffer> | null = null;

  constructor() {
    for (const e of ['pointerup', 'touchend', 'keydown']) addEventListener(e, () => this.wake(), { passive: true });
    document.addEventListener('visibilitychange', () => { if (document.hidden) void this.ctx?.suspend(); else this.wake(); });
  }

  /** Loads the sounds, but cannot make them ready before the first touch. */
  load() { this.pack ??= fetched(url('sounds.pack')).then(r => r.arrayBuffer()); }

  private wake() {
    if (document.hidden) return;
    if (this.ctx) { if (this.ctx.state !== 'running') void this.ctx.resume(); return; }
    this.ctx = new AudioContext({ latencyHint: 'interactive' });
    this.master = this.ctx.createGain();
    this.master.gain.value = 0.9;
    this.master.connect(this.ctx.destination);
    void this.ctx.resume();
    void this.unpack();
  }

  private async unpack() {
    this.load();
    const bytes = await this.pack!, n = new DataView(bytes).getUint32(0, true), head = JSON.parse(new TextDecoder().decode(new Uint8Array(bytes, 4, n)));
    this.long = head.tunes;
    this.strikeUp();
    await Promise.all(Object.entries(head.effects as Record<Effect, [number, number][]>).map(async ([name, places]) => {
      this.effects.set(name as Effect, await Promise.all(places.map(async ([at, size]) => {
        const sound = await this.ctx!.decodeAudioData(bytes.slice(4 + n + at, 4 + n + at + size)), s = sound.getChannelData(0);
        // Every browser leaves a different silence at the front.
        const first = s.findIndex(v => Math.abs(v) > 0.002);
        return { sound, from: Math.max(0, first / sound.sampleRate - 0.001) };
      })));
    }));
  }

  /** `take` counts from 0; without it, the effect chooses. */
  play(e: Effect, volume = 1, take?: number) {
    const takes = this.effects.get(e), ctx = this.ctx;
    if (!takes || !ctx || ctx.state !== 'running' || volume <= 0.02 || !progress.setting('sound')) return;
    // The same sound twice within a moment is only louder, not better.
    const last = this.last.get(e), now = ctx.currentTime;
    if (last && now - last.at < 0.035) return;
    const k = take === undefined ? next(e, takes.length, last, now) : Math.max(0, Math.min(takes.length - 1, take)), s = takes[k];
    this.last.set(e, { at: now, take: k });
    const player = ctx.createBufferSource(), gain = ctx.createGain();
    player.buffer = s.sound;
    gain.gain.value = Math.min(1, volume);
    player.connect(gain).connect(this.master);
    player.start(0, s.from);
  }

  // MARK: Music

  /** Changes the tune, or ends it. */
  music(realm: Realm | null, mood: Mood = 'day') {
    this.wanted = realm && tuneFor(realm, mood);
    this.strikeUp();
  }
  settingsChanged() { this.strikeUp(); }

  private strikeUp() {
    const on = progress.setting('music') ? this.wanted : null, ctx = this.ctx;
    if (!ctx || on === (this.playing?.name ?? null) || on && !this.long[on]) return;
    if (this.playing) {
      const { band, volume } = this.playing;
      volume.gain.setTargetAtTime(0, ctx.currentTime, 0.15);
      band.stop(ctx.currentTime + 0.8);
      this.playing = null;
    }
    if (on) void this.tune(on).then(b => {
      if (this.wanted !== on || this.playing || !progress.setting('music')) return;
      const band = ctx.createBufferSource(), volume = ctx.createGain();
      band.buffer = b;
      band.loop = true;
      // The file goes round a little further at both ends, so a loop of the right length has no seam, wherever it begins.
      band.loopStart = 0.15;
      band.loopEnd = 0.15 + this.long[on];
      volume.gain.value = 0;
      volume.gain.setTargetAtTime(0.45, ctx.currentTime, 0.15);
      band.connect(volume).connect(this.master);
      band.start(0, 0.25);
      this.playing = { name: on, band, volume };
    }).catch(() => { /* no music is no reason to stop */ });
  }

  private tune(name: string): Promise<AudioBuffer> {
    let t = this.tunes.get(name);
    if (!t) {
      // An unpacked tune is large: only the last two stay.
      for (const old of [...this.tunes.keys()].slice(0, -1)) this.tunes.delete(old);
      t = fetched(url(`tune-${name}.mp3`)).then(r => r.arrayBuffer()).then(b => this.ctx!.decodeAudioData(b));
      this.tunes.set(name, t);
      t.catch(() => this.tunes.delete(name));
    }
    return t;
  }
}

export const sound = new Sound();

export function bump(strength: number) {
  if (canBuzz && controls.device === 'touch' && progress.setting('haptics')) navigator.vibrate(strength > 0.9 ? 28 : 14);
}
