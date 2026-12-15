"""Builds Mystaria's game sounds from CC0 recordings and orchestral samples (see audio/LICENSES.md).

Records how every WAV in audio/ and features/crafting/ was made: which source files, trims, pitch shifts,
filters, layering and loop crossfades. The sources are not in this repository. Staged file names:
  kenney_impactsounds_<f>, kenney_rpgaudio_<f>, lav_<folder>_<f>  -> github.com/lavenderdotpet/CC0-Public-Domain-Sounds/<folder>/.../<f>
  vsco_<f>                                                        -> github.com/sgossner/VSCO-2-CE (any folder)/<f>
  anything else                                                   -> OpenGameArt CC0 entry named in audio/LICENSES.md
                                                                     (mirrored at github.com/zuujis-cc0/opengameart-sound-effect*)
Needs numpy and ffmpeg. Overwrites WAVs in place, so commit first.
"""
import subprocess, functools, os, sys, wave
import numpy as np
SR = 44100
SRC = os.environ.get('MYSTARIA_AUDIO_SOURCES', 'audio_sources')

@functools.lru_cache(maxsize=None)
def _decode(name, af):
    chain = 'aresample=44100' + (',' + af if af else '')
    p = subprocess.run(['ffmpeg', '-v', 'error', '-nostdin', '-i', os.path.join(SRC, name), '-ac', '1',
                        '-af', chain, '-ar', '44100', '-f', 'f32le', '-'], capture_output=True, check=True)
    return np.frombuffer(p.stdout, dtype=np.float32).astype(np.float64)

def trim_lead(x, thr_db=-40):
    if len(x) == 0: return x
    pk = np.max(np.abs(x)) + 1e-12
    idx = np.argmax(np.abs(x) > pk * 10 ** (thr_db / 20))
    return x[max(0, idx - int(0.004 * SR)):]

def L(name, start=0.0, dur=None, semis=0.0, hp=None, lp=None, trim=True, fade=0.03, gain=0.0, rev=False):
    af = []
    if semis:
        r = 2 ** (semis / 12)
        af.append(f'asetrate={SR*r:.3f},aresample={SR}')
    if hp: af.append(f'highpass=f={hp}')
    if lp: af.append(f'lowpass=f={lp}')
    x = _decode(name, ','.join(af))
    x = x[int(start * SR):]
    if trim: x = trim_lead(x)
    if dur is not None:
        x = x[:int(dur * SR)].copy()
        n = min(len(x), int(fade * SR))
        if n > 1: x[-n:] *= np.linspace(1, 0, n) ** 2
    else:
        x = x.copy()
    if rev: x = x[::-1].copy()
    return x * 10 ** (gain / 20)

def mix(*parts):
    """parts: (array, offset_sec) or (array, offset_sec, gain_db)"""
    n = 0
    for p in parts:
        n = max(n, int(p[1] * SR) + len(p[0]))
    y = np.zeros(n)
    for p in parts:
        a, off = p[0], int(p[1] * SR)
        g = 10 ** ((p[2] if len(p) > 2 else 0) / 20)
        y[off:off + len(a)] += a * g
    return y

def fit(x, dur, fade=0.06, fin=0.0):
    x = x[:int(dur * SR)].copy()
    n = min(len(x), int(fade * SR))
    if n > 1: x[-n:] *= np.linspace(1, 0, n) ** 2
    m = int(fin * SR)
    if m > 1: x[:m] *= np.linspace(0, 1, m)
    return x

def tail_trim(x, thr_db=-50, pad=0.02):
    pk = np.max(np.abs(x)) + 1e-12
    above = np.nonzero(np.abs(x) > pk * 10 ** (thr_db / 20))[0]
    if len(above) == 0: return x
    end = min(len(x), above[-1] + int(pad * SR))
    y = x[:end].copy()
    n = min(len(y), int(0.02 * SR))
    y[-n:] *= np.linspace(1, 0, n)
    return y

def loopify(x, length, xfade):
    L_, X = int(length * SR), int(xfade * SR)
    assert len(x) >= L_ + X, (len(x), L_ + X)
    seg = x[:L_ + X]
    y = seg[:L_].copy()
    w = np.sin(np.linspace(0, np.pi / 2, X)) ** 2
    y[:X] = seg[:X] * np.sqrt(w) + seg[L_:L_ + X] * np.sqrt(1 - w)
    return y

def read_wav(path):
    with wave.open(path) as w:
        a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768
    return a

def active_rms(x, thr_db=-30):
    pk = np.max(np.abs(x)) + 1e-12
    win = int(0.01 * SR)
    n = len(x) // win
    if n == 0: return np.sqrt(np.mean(x ** 2)) + 1e-12
    r = np.sqrt(np.mean(x[:n * win].reshape(n, win) ** 2, axis=1))
    act = r[r > r.max() * 10 ** (thr_db / 20)]
    return np.sqrt(np.mean(act ** 2)) + 1e-12

def limit(x, ceil, max_gr_db=9.0, look=0.004, rel=0.06):
    """Lookahead peak limiter. Pushes peaks down to ceil, never more than max_gr_db."""
    need = np.minimum(1.0, ceil / (np.abs(x) + 1e-12))
    need = np.maximum(need, 10 ** (-max_gr_db / 20))
    W = int(look * SR) * 2 + 1
    pad = np.pad(need, (W // 2, W // 2), constant_values=1.0)
    g = np.lib.stride_tricks.sliding_window_view(pad, W).min(axis=1)
    a = np.exp(-1.0 / (rel * SR)); out = np.empty_like(g); cur = 1.0
    for i in range(len(g)):
        v = g[i]
        cur = v if v < cur else v + (cur - v) * a
        out[i] = cur
    return x * out

def write_wav(path, x, ref, gain_db=0.0, ceiling_db=-1.0, loop=False):
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x)
    target = active_rms(ref) * 10 ** (gain_db / 20)
    ceil = 10 ** (ceiling_db / 20)
    for _ in range(3):
        x = x * (target / active_rms(x))
        if np.max(np.abs(x)) <= ceil: break
        x = limit(x, ceil * 0.97)
    pk = np.max(np.abs(x))
    if pk > ceil: x *= ceil / pk
    if not loop:
        n = min(len(x), int(0.001 * SR))
        if n > 1: x[:n] *= np.linspace(0, 1, n)
    data = np.clip(np.round(x * 32767), -32768, 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

# ---------------------------------------------------------------- recipes
_L = L

USED = []
def L(name, *a, **k):
    USED.append(name)
    return _L(name, *a, **k)

K = 'kenney_impactsounds_'; R = 'kenney_rpgaudio_'; V = 'vsco_'
G = {'G4': V+'glock_medium_G4.wav', 'C5': V+'glock_medium_C5.wav', 'G5': V+'glock_medium_G5.wav',
     'C6': V+'glock_medium_C6.wav', 'G6': V+'glock_medium_G6.wav', 'C7': V+'glock_medium_C7.wav'}
def glock(note, dur=1.0):
    alias = {'E6': ('C6', 4), 'E5': ('C5', 4), 'A5': ('G5', 2), 'D6': ('C6', 2)}
    base, s = alias.get(note, (note, 0))
    return L(G[base], semis=s, dur=dur, fade=0.3)
def xylo(note, dur=0.8):
    return L(V + f'Xylo_Medium_{note}_ff_01_far.wav', dur=dur, fade=0.2)
def one(name, d, **k):
    return fit(tail_trim(L(name, **k)), d)
def xcat(a, b, xf):
    X = int(xf * SR); w = np.linspace(0, 1, X)
    return np.concatenate([a[:-X], a[-X:] * np.sqrt(1 - w) + b[:X] * np.sqrt(w), b[X:]])

R_ = {}
def r(name):
    def deco(f): R_[name] = f; return f
    return deco

# ---------- mining ----------
for i, n in enumerate(['fantozzi_stone_L1.flac', 'fantozzi_stone_R1.flac', 'fantozzi_stone_L2.flac', 'fantozzi_stone_R2.flac'], 1):
    R_[f'footstep_walk_{i}'] = (lambda n=n: one(n, 0.32))
for i in range(1, 5):
    R_[f'footstep_sprint_{i}'] = (lambda i=i: one(K + f'footstep_concrete_00{i-1}.ogg', 0.3))
R_['pickaxe_swing_1'] = lambda: one('lav_Micro_Pack_-_Organic_Wooshes_Swish_1.wav', 0.35)
R_['pickaxe_swing_2'] = lambda: one('lav_Micro_Pack_-_Organic_Wooshes_Swish_2.wav', 0.35)
for i in range(1, 4):
    R_[f'impact_soft_{i}'] = (lambda i=i: one(K + f'impactSoft_medium_00{i-1}.ogg', 0.32))
    R_[f'impact_stone_{i}'] = (lambda i=i: one(K + f'impactMining_00{i-1}.ogg', 0.5))
R_['impact_hard_1'] = lambda: fit(mix((L(K+'impactMining_003.ogg'), 0), (L('pings_1.wav', dur=0.5, fade=0.2), 0.0, -9)), 0.55)
R_['impact_hard_2'] = lambda: fit(mix((L(K+'impactMining_004.ogg'), 0), (L('pings_2.wav', dur=0.5, fade=0.2), 0.0, -9)), 0.55)
R_['impact_hard_3'] = lambda: fit(mix((L(K+'impactMining_001.ogg', semis=2), 0), (L('pings_5.wav', dur=0.5, fade=0.2), 0.0, -9)), 0.55)
R_['impact_ore_1'] = lambda: fit(mix((L(K+'impactMining_002.ogg'), 0), (glock('G6', 0.8), 0.02, -6)), 0.85)
R_['impact_ore_2'] = lambda: fit(mix((L(K+'impactMining_000.ogg'), 0), (glock('C7', 0.8), 0.02, -6)), 0.85)
R_['impact_ore_3'] = lambda: fit(mix((L(K+'impactMining_004.ogg'), 0), (glock('G6', 0.8), 0.02, -6), (glock('C7', 0.6), 0.08, -12)), 0.85)
R_['terrain_break_1'] = lambda: fit(mix((L('rock_break.ogg'), 0), (L('lav_100-cc0-sfx-2_sfx100v2_stones_01.ogg'), 0.12, -4)), 0.95)
R_['terrain_break_2'] = lambda: fit(mix((L('lav_75-cc0-breaking-falling-hit-sfx_bfh1_breaking_01.ogg'), 0), (L('lav_100-cc0-sfx-2_sfx100v2_stones_02.ogg'), 0.15, -5)), 1.0)
R_['resource_collect'] = lambda: fit(mix((xylo('G5'), 0), (xylo('C6'), 0.1)), 0.7)
R_['support_place'] = lambda: fit(mix((L(K+'impactWood_heavy_000.ogg'), 0), (L(K+'impactPlank_medium_000.ogg'), 0.13, -4)), 0.6)
R_['support_remove'] = lambda: fit(mix((L(R+'creak1.ogg'), 0, -3), (L(K+'impactWood_medium_001.ogg'), 0.3)), 0.75)
R_['prospect_faint'] = lambda: fit(glock('G5'), 0.6)
R_['prospect_moderate'] = lambda: fit(mix((glock('G5'), 0), (glock('E6'), 0.13)), 0.75)
R_['prospect_strong'] = lambda: fit(mix((glock('G5'), 0), (glock('E6'), 0.13), (glock('C7'), 0.26)), 0.95)
R_['prospect_negative'] = lambda: fit(mix((L(V+'LogDrumLo_MedM_v2_rr1_Sum.wav'), 0), (L(V+'Marimba_hit_Outrigger_C2_loud_01.wav', dur=0.6), 0, -6)), 0.5)
def rumble():
    base = mix((L('shake.flac', start=0.3, trim=False, dur=4.8), 0),
               (L(V+'Timpani1_Roll_v3_rr1_Sum.wav', start=2.0, trim=False, dur=4.8, lp=500), 0, -2),
               (L('tree_creak.flac', start=1.0, dur=1.6, semis=-7, fade=0.4), 1.2, -10),
               (L('lav_100-cc0-sfx-2_sfx100v2_stones_03.ogg', dur=0.6), 2.9, -12))
    return loopify(base, 4.0, 0.6)
R_['structure_rumble_loop'] = rumble
R_['cave_in_1'] = lambda: fit(L('cave_in.ogg'), 2.6)
R_['cave_in_2'] = lambda: fit(mix((L('shake.flac', start=1.2), 0), (L('lav_75-cc0-breaking-falling-hit-sfx_bfh1_breaking_02.ogg'), 0.15, -3), (L('lav_100-cc0-sfx-2_sfx100v2_stones_03.ogg'), 0.7, -5)), 2.4)
R_['player_hurt_1'] = lambda: fit(mix((L(K+'impactPunch_medium_000.ogg'), 0), (L(R+'cloth1.ogg', dur=0.3), 0.0, -10)), 0.38)
R_['player_hurt_2'] = lambda: fit(mix((L(K+'impactPunch_medium_002.ogg'), 0), (L(R+'cloth2.ogg', dur=0.3), 0.0, -10)), 0.38)
R_['tool_exhausted'] = lambda: one(K+'impactPlate_heavy_000.ogg', 0.5, lp=2500)
def cave_amb():
    a = L('atmosbasement.flac', trim=False)
    b = L('atmosbasement.flac', start=2.0, trim=False, dur=9.0)
    base = xcat(a, b, 1.5)
    base = mix((base, 0), (L('water_drops_1.ogg', trim=False), 4.0, -4), (L('water_drops_1.ogg', start=1.0, trim=False), 16.0, -6))
    return loopify(base, 24.0, 3.0)
R_['cave_ambience_loop'] = cave_amb

# ---------- crafting shell ----------
R_['craft_open'] = lambda: one(R+'handleSmallLeather.ogg', 0.45)
R_['craft_step_start'] = lambda: one('blacksmithhammer.wav', 0.5, lp=6000)
R_['craft_grade_s'] = lambda: fit(mix((glock('C6'), 0), (glock('E6'), 0.12), (glock('G6'), 0.24), (glock('C7', 1.3), 0.36), (L(V+'Triangle3-Hit_v1_rr2_Sum.wav', dur=1.2, fade=0.4), 0.36, -12)), 1.6)
R_['craft_grade_a'] = lambda: fit(mix((glock('C6'), 0), (glock('E6'), 0.13), (glock('G6', 1.0), 0.26)), 1.25)
R_['craft_grade_b'] = lambda: fit(mix((glock('G5'), 0), (glock('C6'), 0.15)), 0.9)
R_['craft_grade_c'] = lambda: fit(mix((L(V+'Marimba_hit_Outrigger_G4_loud_01.wav', dur=0.8), 0), (L(V+'Marimba_hit_Outrigger_C4_loud_01.wav', dur=0.8), 0.18)), 0.85)
R_['craft_grade_f'] = lambda: fit(mix((L(V+'Marimba_hit_Outrigger_F3_loud_01.wav', dur=0.8), 0), (L(V+'Marimba_hit_Outrigger_C2_loud_01.wav', dur=0.8), 0.2), (L(V+'LogDrumLo_MedM_v1_rr1_Sum.wav'), 0.2, -6)), 0.9)
R_['craft_record'] = lambda: fit(L(V+'glock_fx_up_pentatonic_med_01.wav'), 1.0, fade=0.3)
R_['craft_assemble'] = lambda: fit(mix((L(K+'impactWood_medium_000.ogg'), 0), (L(K+'impactWood_medium_002.ogg'), 0.2)), 0.6)
R_['craft_assemble_hit'] = lambda: fit(mix((L(K+'impactWood_light_001.ogg'), 0), (L(K+'impactMetal_light_000.ogg'), 0, -8)), 0.3)
R_['craft_transmute'] = lambda: fit(mix((L(V+'BellTree_Stroke1_v1_Sum.wav'), 0), (L(V+'glock_fx_up_chromatic_fast_01.wav'), 0.05, -6)), 1.3, fade=0.4)
R_['craft_standin_done'] = lambda: fit(L(V+'Triangle3-Hit_v1_rr1_Sum.wav'), 0.5, fade=0.25)
R_['craft_tool_break'] = lambda: fit(mix((L('lav_100-CC0-wood-metal-SFX_wood_breaking_01.ogg'), 0), (L('lav_100-CC0-wood-metal-SFX_metal_falling_01.ogg'), 0.1, -4)), 1.2)
R_['craft_tool_swap'] = lambda: one(R+'beltHandle2.ogg', 0.35)

# ---------- alloying ----------
R_['alloy_pour_1'] = lambda: one('lav_100-cc0-sfx-2_sfx100v2_stones_01.ogg', 0.4)
R_['alloy_pour_2'] = lambda: one('lav_100-cc0-sfx-2_sfx100v2_stones_02.ogg', 0.4)
R_['alloy_spoil_1'] = lambda: fit(mix((L(K+'impactSoft_heavy_000.ogg'), 0), (L('steam_2.wav', dur=0.8, fade=0.3), 0.05, -6)), 0.9)
R_['alloy_stir_1'] = lambda: one('lav_25-CC0-mud-sfx_mud_02.ogg', 0.45)
R_['alloy_stir_2'] = lambda: one('lav_25-CC0-mud-sfx_mud_03.ogg', 0.45)
R_['alloy_tip_1'] = lambda: fit(mix((L(R+'metalPot1.ogg'), 0), (L('lav_25-CC0-mud-sfx_mud_05.ogg'), 0.15, -4)), 0.9)

# ---------- carving ----------
for i, (s, d) in enumerate([(0.30, 0.40), (0.77, 0.40), (1.14, 0.45)], 1):
    R_[f'carve_saw_{i}'] = (lambda s=s, d=d: fit(L('saw_starninjas.ogg', start=s, trim=False), d, fin=0.02))
for i, s in enumerate([0.0, 0.40, 0.66], 1):
    R_[f'carve_chisel_{i}'] = (lambda s=s: fit(L('woodcutting.ogg', start=s), 0.3))
for i, (n, d) in enumerate([('pings_27.wav', 0.30), ('pings_28.wav', 0.33), ('pings_29.wav', 0.36)], 1):
    R_[f'carve_file_{i}'] = (lambda n=n, d=d: fit(L(n, start=0.04), d, fin=0.02))
R_['carve_chunk_1'] = lambda: one('lav_100-CC0-wood-metal-SFX_wood_falling_01.ogg', 0.6)
R_['carve_chunk_2'] = lambda: one('lav_100-CC0-wood-metal-SFX_wood_falling_02.ogg', 0.6)
R_['carve_select_1'] = lambda: fit(L(V+'Claves1_Hit_v1_rr1_Sum.wav'), 0.25)

# ---------- casting ----------
for i, s in enumerate([0.86, 1.28, 2.08], 1):
    R_[f'cast_pour_thin_{i}'] = (lambda s=s: fit(L('lav_40-cc0-water-splash-slime-sfx_loop_water_01.ogg', start=s, trim=False, hp=600), 0.2, fin=0.02))
for i, s in enumerate([0.47, 1.03, 1.5], 1):
    R_[f'cast_pour_{i}'] = (lambda s=s: fit(L(V+'bubbles.wav', start=s, trim=False), 0.26, fin=0.02))
for i, n in enumerate(['mud_01', 'mud_02', 'mud_08'], 1):
    R_[f'cast_pour_heavy_{i}'] = (lambda n=n: one(f'lav_25-CC0-mud-sfx_{n}.ogg', 0.32, semis=-3))
R_['cast_splash_1'] = lambda: fit(mix((L('lav_40-cc0-water-splash-slime-sfx_splash_01.ogg'), 0), (L('steam_3.wav', dur=0.5), 0.05, -12)), 0.45)
R_['cast_splash_2'] = lambda: fit(mix((L('lav_40-cc0-water-splash-slime-sfx_splash_02.ogg'), 0), (L('steam_4.wav', dur=0.5), 0.05, -12)), 0.45)
R_['cast_sizzle_1'] = lambda: fit(L('steam_1.wav'), 0.5, fin=0.02)
R_['cast_sizzle_2'] = lambda: fit(L('steam_4.wav'), 0.5, fin=0.02)
R_['cast_tink_1'] = lambda: fit(glock('G6', 1.0), 1.0)
R_['cast_grip_1'] = lambda: one(R+'metalLatch.ogg', 0.22)
R_['cast_done_1'] = lambda: fit(mix((L(K+'impactMetal_medium_000.ogg'), 0), (L('steam_5.wav'), 0.02, -6), (glock('G5'), 0.15, -4)), 1.2)
R_['cast_freeze_1'] = lambda: fit(mix((L('ice_LedasLuzta2.ogg'), 0), (L(K+'impactPlate_light_001.ogg'), 0, -6), (L('steam_3.wav', dur=0.8, fade=0.4), 0.1, -14)), 1.0)

# ---------- forging ----------
R_['forge_ring_bright_1'] = lambda: fit(L(V+'Anvil_Hit1_v3_Sum.wav'), 1.4, fade=0.4)
R_['forge_ring_bright_2'] = lambda: fit(L(V+'Anvil_Hit1_v2_Sum.wav'), 1.4, fade=0.4)
R_['forge_ring_bright_3'] = lambda: fit(L(V+'Anvil_Hit1_v3_Sum.wav', semis=1), 1.4, fade=0.4)
for i, (a, b) in enumerate([('dullmetal_01.wav', '000'), ('dullmetal_02.wav', '001'), ('dullmetal_04.wav', '002')], 1):
    R_[f'forge_ring_dull_{i}'] = (lambda a=a, b=b: fit(mix((L(a), 0), (L(K + f'impactMetal_heavy_{b}.ogg'), 0, -4)), 0.6))
R_['forge_thud_1'] = lambda: one(K+'impactPlate_heavy_001.ogg', 0.4, lp=1500)
R_['forge_thud_2'] = lambda: one(K+'impactPlate_heavy_002.ogg', 0.4, lp=1500)
for i, n in enumerate(['pings_4.wav', 'pings_6.wav', 'pings_8.wav'], 1):
    R_[f'forge_chisel_{i}'] = (lambda n=n: fit(L(n), 0.4, fade=0.15))
R_['forge_miss_1'] = lambda: one('swish_3.wav', 0.35)
R_['forge_reheat_1'] = lambda: fit(mix((L('catching_fire.ogg'), 0), (L('fire_crackling.wav', start=0.3, trim=False, dur=1.4, fade=0.4), 0.1, -3)), 1.5)
R_['forge_take_out_1'] = lambda: one(R+'metalPot2.ogg', 0.45)
R_['forge_match_chime_1'] = lambda: fit(mix((glock('G5'), 0), (glock('C6'), 0.09), (glock('E6'), 0.18), (glock('G6', 0.9), 0.27)), 1.15)
R_['forge_done_1'] = lambda: fit(mix((L(V+'Anvil_Hit1_v3_Sum.wav'), 0), (glock('C7'), 0.12, -6), (L(V+'Triangle3-Hit_v2_rr1_Sum.wav', dur=1.3, fade=0.4), 0.12, -12)), 1.5)
R_['forge_fail_1'] = lambda: fit(mix((L(K+'impactPlate_heavy_003.ogg'), 0), (L(V+'Timpani1_Hit_v1_rr1_Sum.wav', dur=1.0), 0, -4)), 1.0)
R_['forge_burn_1'] = lambda: fit(mix((L('steam_2.wav'), 0), (L('fire_crackling.wav', start=1.0, trim=False, dur=1.4, fade=0.4), 0, -8)), 1.4, fin=0.02)
R_['forge_tool_burn_1'] = lambda: fit(mix((L('catching_fire.ogg'), 0, -3), (L('steam_4.wav'), 0.05)), 1.4)
R_['forge_scorch_1'] = lambda: fit(L('steam_5.wav', hp=1000), 0.45, fin=0.01)
R_['forge_tool_pick_1'] = lambda: one(R+'metalClick.ogg', 0.25)
R_['forge_tired_1'] = lambda: one('lav_Micro_Pack_-_Organic_Wooshes_Gentle_Swish.wav', 0.6, semis=-5, lp=3000)
R_['forge_start_1'] = lambda: fit(L(V+'Anvil_Hit1_v1_Sum.wav'), 0.7, fade=0.3)

# ---------- pressing ----------
R_['press_pick_1'] = lambda: one('lav_80-CC0-RPG-SFX_item_stone_01.ogg', 0.35)
R_['press_pick_2'] = lambda: one('lav_80-CC0-RPG-SFX_item_stone_02.ogg', 0.35)
R_['press_drop_1'] = lambda: one('lav_100-cc0-sfx-2_sfx100v2_stones_03.ogg', 0.45)
R_['press_drop_2'] = lambda: one('kdd_stone01.ogg', 0.4)
for i in range(1, 4):
    R_[f'press_chip_{i}'] = (lambda i=i: one(K + f'impactPlate_light_00{i-1}.ogg', 0.45))
    R_[f'press_crack_{i}'] = (lambda i=i: fit(mix((L(f'lav_100-CC0-wood-metal-SFX_wood_cracking_0{i}.ogg'), 0), (L(K + f'impactWood_light_00{i+1}.ogg'), 0, -8)), 0.6))
R_['press_thud_1'] = lambda: one(K+'impactSoft_heavy_001.ogg', 0.35)
R_['press_thud_2'] = lambda: one(K+'impactSoft_heavy_002.ogg', 0.35)
R_['press_brush_1'] = lambda: fit(L('lav_BB_Retail_Therapy_Sample_Pack_Course_Fabric_1.wav'), 0.4, fin=0.02)
R_['press_brush_2'] = lambda: fit(L('lav_BB_Retail_Therapy_Sample_Pack_Course_Fabric_2.wav'), 0.4, fin=0.02)
R_['press_screw_1'] = lambda: fit(L(V+'Ratchet1-Slow_v1_rr1_Sum.wav', start=0.08, lp=6000), 0.65)
R_['press_thunk_1'] = lambda: fit(mix((L(K+'impactWood_heavy_002.ogg'), 0), (L(K+'impactPlank_medium_002.ogg'), 0.03, -4)), 0.8)
R_['press_refused_1'] = lambda: fit(L(V+'LogDrumHi_MedM_v1_rr1_Sum.wav'), 0.3)
R_['press_done_1'] = lambda: fit(mix((L(K+'impactWood_heavy_003.ogg'), 0), (glock('G5'), 0.1, -5)), 1.1)

# ---------- quenching ----------
R_['quench_band'] = lambda: fit(glock('C6'), 1.0)
for i in range(1, 4):
    R_[f'quench_bubble_{i}'] = (lambda i=i: one(f'lav_40-cc0-water-splash-slime-sfx_bubble_0{i}.ogg', 0.45))
R_['quench_crack'] = lambda: fit(mix((L(K+'impactGlass_medium_000.ogg'), 0), (L('lav_100-CC0-wood-metal-SFX_wood_cracking_02.ogg'), 0, -6)), 1.0)
R_['quench_enter_air'] = lambda: one('lav_Micro_Pack_-_Organic_Wooshes_Classic_Swish_1.wav', 0.8, semis=-3)
R_['quench_enter_oil'] = lambda: fit(mix((L('catching_fire.ogg'), 0), (L('lav_30-cc0-sfx-loops_water_boiling.ogg', start=0.5, trim=False, dur=1.4, lp=2500, fade=0.4), 0.05, -2), (L('steam_3.wav', lp=3000, dur=1.3, fade=0.4), 0.05, -8)), 1.5)
R_['quench_enter_water'] = lambda: fit(mix((L('lav_40-cc0-water-splash-slime-sfx_splash_03.ogg'), 0), (L('steam_1.wav'), 0.05, -2)), 1.8)
R_['quench_lift'] = lambda: fit(mix((L('lav_40-cc0-water-splash-slime-sfx_splash_05.ogg'), 0, -3), (L('lav_40-cc0-water-splash-slime-sfx_loop_water_01.ogg', start=1.8, trim=False, dur=0.7, fade=0.3), 0.15, -8)), 0.9)
R_['quench_refused'] = lambda: fit(L(V+'LogDrumHi_MedM_v2_rr1_Sum.wav'), 0.35)
R_['quench_select'] = lambda: fit(L(V+'Claves1_Hit_v2_rr1_Sum.wav'), 0.25)
R_['quench_stir_1'] = lambda: fit(L('lav_40-cc0-water-splash-slime-sfx_loop_water_01.ogg', start=1.0, trim=False, lp=3000), 0.3, fin=0.03)
R_['quench_stir_2'] = lambda: fit(L('lav_40-cc0-water-splash-slime-sfx_loop_water_01.ogg', start=2.3, trim=False, lp=3000), 0.3, fin=0.03)

# ---------- sintering ----------
R_['sinter_done_1'] = lambda: fit(mix((L(K+'impactMetal_medium_001.ogg'), 0), (glock('G5'), 0.12, -4)), 1.2)
R_['sinter_slump_1'] = lambda: fit(mix((L(K+'impactSoft_medium_003.ogg'), 0), (L('lav_25-CC0-mud-sfx_mud_08.ogg'), 0.05, -3), (L('steam_3.wav', dur=1.0, fade=0.4), 0.05, -8)), 1.1)

# ---------- smelting ----------
R_['smelt_ash_1'] = lambda: one('shovel.ogg', 0.55)
R_['smelt_ash_2'] = lambda: fit(L('dig_underground.mp3', start=0.12), 0.5)
R_['smelt_bellows_1'] = lambda: fit(mix((L('lav_Micro_Pack_-_Organic_Wooshes_Gentle_Swish.wav', semis=-4, lp=1500), 0), (L(R+'creak2.ogg'), 0, -9)), 0.5)
R_['smelt_bellows_2'] = lambda: fit(mix((L('lav_Micro_Pack_-_Organic_Wooshes_Swish_2.wav', semis=-6, lp=1500), 0), (L(R+'creak3.ogg'), 0, -9)), 0.5)
R_['smelt_coal_1'] = lambda: fit(mix((L('lav_100-cc0-sfx-2_sfx100v2_stones_01.ogg'), 0), (L('fire_crackling.wav', start=0.3, trim=False, dur=0.5), 0.05, -8)), 0.5)
R_['smelt_coal_2'] = lambda: fit(mix((L('lav_100-cc0-sfx-2_sfx100v2_stones_02.ogg'), 0), (L('kdd_gravel.ogg', dur=0.4), 0.04, -6)), 0.5)
R_['smelt_fail'] = lambda: fit(mix((L(K+'impactSoft_heavy_003.ogg'), 0), (L('steam_2.wav', dur=1.1, fade=0.4), 0.05, -4), (L(V+'Timpani1_Hit_v3_rr2_Sum.wav', dur=1.2), 0, -6)), 1.2)
R_['smelt_fire_low'] = lambda: fit(L('fire_crackling.wav', start=1.0, trim=False), 0.8, fin=0.08)
def roar():
    base = mix((L('fireplace.wav', start=5.0, trim=False, dur=4.8), 0), (L('fire_crackling.wav', trim=False), 0.5, -4))
    return loopify(base, 4.0, 0.6)
R_['smelt_fire_roar_loop'] = roar
R_['smelt_melt_done'] = lambda: fit(mix((L('boiling.ogg', start=0.1, trim=False, dur=1.1, fade=0.4), 0, -2), (glock('G5'), 0.2, -4), (glock('C6', 1.0), 0.32, -4)), 1.4, fin=0.03)
R_['smelt_overheat'] = lambda: fit(mix((L('steam_1.wav', dur=0.7), 0, -3), (xylo('C6', 0.4), 0.0), (xylo('G5', 0.5), 0.16)), 0.7)
R_['smelt_refused'] = lambda: fit(L(V+'LogDrumLo_MedM_v1_rr1_Sum.wav'), 0.2)

if __name__ == '__main__':
    # usage: MYSTARIA_AUDIO_SOURCES=<dir of staged sources> python3 audio/tools/build_natural_audio.py <file.wav>...
    # With no files, rebuilds every WAV that has a recipe. Each output is level-matched to the file it overwrites.
    repo = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    wanted = sys.argv[1:]
    for root, _, files in os.walk(repo):
        if '/.git' in root or '/.godot' in root: continue
        for fn in sorted(files):
            stem = os.path.splitext(fn)[0]
            if not fn.endswith('.wav') or stem not in R_: continue
            if wanted and fn not in wanted: continue
            path = os.path.join(root, fn)
            USED.clear()
            y = R_[stem]()
            write_wav(path, y, read_wav(path), loop=stem.endswith('_loop'))
            print(os.path.relpath(path, repo), f'{len(y)/SR:.2f}s', ', '.join(sorted(set(USED))))
