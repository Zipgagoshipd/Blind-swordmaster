"""임시 효과음 생성기 (파이썬 표준 라이브러리만 씀).

assets/sfx/ 에 44.1kHz 16비트 모노 WAV 를 만든다.
나중에 녹음한 소리로 바꿀 때는 같은 이름의 파일만 덮어쓰면 된다.
반복 재생하는 소리(_loop)는 끝과 처음이 이어지게 겹쳐 만든다.

실행: python3 tools/gen_sfx.py [묶음 이름...]
"""
import math
import os
import random
import struct
import wave

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sfx")
TAU = math.tau


# ---------------------------------------------------------------- 기본 도구

def silence(sec):
    return [0.0] * int(sec * SR)


def noise(n, rng):
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def mix_into(dst, src, at=0.0, gain=1.0):
    start = int(at * SR)
    if start + len(src) > len(dst):
        dst.extend([0.0] * (start + len(src) - len(dst)))
    for i, v in enumerate(src):
        dst[start + i] += v * gain
    return dst


def env_exp(n, rate, attack=0.002):
    a = max(1, int(attack * SR))
    out = []
    for i in range(n):
        t = i / SR
        e = math.exp(-rate * t)
        if i < a:
            e *= i / a
        out.append(e)
    return out


def apply_env(sig, env):
    return [s * e for s, e in zip(sig, env)]


def lowpass(sig, cutoff):
    """한 극 저역 통과. cutoff 는 숫자 또는 시간에 따른 함수."""
    out = []
    y = 0.0
    for i, x in enumerate(sig):
        fc = cutoff(i / SR) if callable(cutoff) else cutoff
        a = 1.0 - math.exp(-TAU * fc / SR)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff):
    low = lowpass(sig, cutoff)
    return [x - l for x, l in zip(sig, low)]


def bandpass(sig, freq, q=1.0):
    """RBJ 대역 통과. freq 는 숫자 또는 시간에 따른 함수."""
    out = []
    x1 = x2 = y1 = y2 = 0.0
    for i, x in enumerate(sig):
        f = freq(i / SR) if callable(freq) else freq
        f = min(max(f, 20.0), SR * 0.45)
        w0 = TAU * f / SR
        alpha = math.sin(w0) / (2.0 * q)
        b0, b1, b2 = alpha, 0.0, -alpha
        a0, a1, a2 = 1.0 + alpha, -2.0 * math.cos(w0), 1.0 - alpha
        y = (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, x
        y2, y1 = y1, y
        out.append(y)
    return out


def partials(sec, f0, ratios, decays, amps=None, detune=None, attack=0.001):
    """맞부딪친 쇠붙이나 나무처럼 배음이 따로 사라지는 소리."""
    n = int(sec * SR)
    out = [0.0] * n
    amps = amps or [1.0 / (k + 1) for k in range(len(ratios))]
    for k, (r, d) in enumerate(zip(ratios, decays)):
        f = f0 * r
        if f >= SR * 0.45:
            continue
        beat = detune[k] if detune else 0.0
        a = amps[k]
        ph = random.random() * TAU
        for i in range(n):
            t = i / SR
            v = math.sin(TAU * f * t + ph)
            if beat:
                v = 0.5 * (v + math.sin(TAU * (f + beat) * t + ph * 0.7))
            out[i] += a * v * math.exp(-d * t)
    a = max(1, int(attack * SR))
    for i in range(min(a, n)):
        out[i] *= i / a
    return out


def sine_sweep(sec, f_start, f_end, rate, curve=1.0):
    n = int(sec * SR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        k = (t / sec) ** curve
        f = f_start + (f_end - f_start) * k
        ph += TAU * f / SR
        out.append(math.sin(ph) * math.exp(-rate * t))
    return out


def saw(sec, freq, rng=None, jitter=0.0):
    n = int(sec * SR)
    out = []
    ph = 0.0
    for i in range(n):
        f = freq(i / SR) if callable(freq) else freq
        if rng and jitter:
            f *= 1.0 + rng.uniform(-jitter, jitter)
        ph = (ph + f / SR) % 1.0
        out.append(2.0 * ph - 1.0)
    return out


def reverb(sig, room=0.8, wet=0.3, tail=1.0):
    """슈뢰더 잔향: 산골짜기와 빈 절에 울리는 느낌."""
    sig = sig + [0.0] * int(tail * SR)
    combs = [(1557, room * 0.84), (1617, room * 0.82), (1491, room * 0.86), (1422, room * 0.85)]
    acc = [0.0] * len(sig)
    for delay, fb in combs:
        buf = [0.0] * delay
        idx = 0
        lp = 0.0
        for i, x in enumerate(sig):
            y = buf[idx]
            lp = y * 0.7 + lp * 0.3
            buf[idx] = x + lp * fb
            idx = (idx + 1) % delay
            acc[i] += y * 0.25
    for delay in (225, 556):
        buf = [0.0] * delay
        idx = 0
        out = []
        for x in acc:
            b = buf[idx]
            y = -x + b
            buf[idx] = x + b * 0.5
            idx = (idx + 1) % delay
            out.append(y)
        acc = out
    return [d * (1.0 - wet) + w * wet for d, w in zip(sig, acc)]


def fade_tail(sig, sec=0.02):
    n = min(len(sig), int(sec * SR))
    for i in range(n):
        sig[-1 - i] *= i / n
    return sig


def normalize(sig, peak=0.89):
    m = max(1e-9, max(abs(v) for v in sig))
    return [v * peak / m for v in sig]


def loopify(sig, cross=0.5):
    """끝 부분을 처음에 겹쳐 끊김 없이 반복되게 한다."""
    c = int(cross * SR)
    body = sig[:-c]
    tail = sig[-c:]
    for i in range(c):
        k = i / c
        body[i] = body[i] * k + tail[i] * (1.0 - k)
    return body


def write(name, sig, peak=0.89, keep_level=False):
    if not keep_level:
        sig = normalize(sig, peak)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = bytearray()
        for v in sig:
            frames += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
        w.writeframes(bytes(frames))


# ---------------------------------------------------------------- 주인공

def step(rng, cut=1200.0, thump=95.0, length=0.13, crunch=0.0):
    n = int(length * SR)
    s = apply_env(lowpass(noise(n, rng), cut), env_exp(n, 38.0, 0.003))
    t = [math.sin(TAU * thump * i / SR) * math.exp(-30.0 * i / SR) * 0.6 for i in range(n)]
    out = [a + b for a, b in zip(s, t)]
    if crunch:
        c = apply_env(bandpass(noise(n, rng), 2600.0, 1.4), env_exp(n, 60.0, 0.001))
        out = [a + b * crunch for a, b in zip(out, c)]
    return fade_tail(out)


def gen_player():
    rng = random.Random(11)
    for k in range(3):
        write("step_%d" % (k + 1), step(rng, cut=rng.uniform(900, 1500), thump=rng.uniform(80, 110)), 0.7)
    for k in range(2):
        write("step_run_%d" % (k + 1), step(rng, cut=rng.uniform(1500, 2100), thump=rng.uniform(75, 95), length=0.16, crunch=0.6), 0.85)
    write("step_quiet", step(rng, cut=600.0, thump=70.0, length=0.08), 0.35)

    n = int(0.3 * SR)
    land = apply_env(lowpass(noise(n, rng), 700.0), env_exp(n, 18.0))
    drop = sine_sweep(0.3, 90.0, 45.0, 14.0)
    write("land", fade_tail([a + b * 0.8 for a, b in zip(land, drop)]), 0.8)

    n = int(0.18 * SR)
    flap = bandpass(noise(n, rng), lambda t: 900 + 1600 * t / 0.18, 1.2)
    flap = [v * math.sin(math.pi * i / n) for i, v in enumerate(flap)]
    write("jump", flap, 0.45)

    # 지팡이로 땅을 두드리는 나무 소리와 산골 잔향
    knock = partials(0.5, 700.0, [1.0, 2.76, 5.4], [28.0, 45.0, 70.0], [1.0, 0.5, 0.25])
    click = apply_env(highpass(noise(int(0.004 * SR), rng), 2000.0), env_exp(int(0.004 * SR), 400.0))
    mix_into(knock, click, 0.0, 0.6)
    write("staff_tap", reverb(knock, room=0.86, wet=0.38, tail=1.2))

    # 칼 휘두르는 바람 소리 두 가지
    for k, (f0, f1) in enumerate([(3200, 900), (2600, 700)]):
        n = int(0.22 * SR)
        sw = bandpass(noise(n, rng), lambda t, a=f0, b=f1: a + (b - a) * t / 0.22, 1.6)
        sw = [v * math.sin(math.pi * i / n) ** 1.5 for i, v in enumerate(sw)]
        write("slash_%d" % (k + 1), sw, 0.7)

    # 발도: 빠른 바람 + 쇳소리
    n = int(0.14 * SR)
    sw = bandpass(noise(n, rng), lambda t: 4200 - 2800 * t / 0.14, 2.0)
    sw = [v * math.sin(math.pi * i / n) for i, v in enumerate(sw)]
    ring = partials(0.9, 1250.0, [1.0, 2.76, 5.4, 8.93], [5.0, 8.0, 12.0, 18.0], [0.6, 0.4, 0.25, 0.15])
    out = []
    mix_into(out, sw, 0.0, 1.0)
    mix_into(out, ring, 0.09, 0.8)
    write("iaido", reverb(out, room=0.8, wet=0.25, tail=0.6))

    # 칼집에 꽂는 딸깍
    out = []
    for at in (0.0, 0.06):
        c = apply_env(bandpass(noise(int(0.03 * SR), rng), 3200.0, 2.0), env_exp(int(0.03 * SR), 120.0))
        mix_into(out, c, at)
    mix_into(out, partials(0.25, 2100.0, [1.0, 2.4], [25.0, 40.0], [0.4, 0.2]), 0.06)
    write("sheath", out, 0.7)

    # 쇳소리: 패링, 처치, 그냥 막음
    def metal(f0, sec, decay_scale, thud=0.0):
        m = partials(sec, f0, [1.0, 2.76, 5.40, 8.93, 13.34], [2.4 * decay_scale, 3.8 * decay_scale, 6.0 * decay_scale, 9.0 * decay_scale, 13.0 * decay_scale], [1.0, 0.7, 0.45, 0.3, 0.2])
        tr = apply_env(highpass(noise(int(0.006 * SR), rng), 1500.0), env_exp(int(0.006 * SR), 300.0))
        mix_into(m, tr, 0.0, 1.2)
        if thud:
            mix_into(m, sine_sweep(0.3, 120.0, 50.0, 12.0), 0.0, thud)
        return m
    write("clang_parry", reverb(metal(640.0, 1.8, 1.0), room=0.88, wet=0.35, tail=1.0))
    write("clang_kill", reverb(metal(470.0, 2.0, 0.9, thud=0.9), room=0.88, wet=0.35, tail=1.0))
    write("clang_block", metal(900.0, 0.6, 3.0), 0.75)

    n = int(0.2 * SR)
    hit = apply_env(lowpass(noise(n, rng), 550.0), env_exp(n, 22.0))
    mix_into(hit, sine_sweep(0.2, 140.0, 60.0, 16.0), 0.0, 0.9)
    write("hit_flesh", hit, 0.8)

    # 맞았을 때: 둔탁한 소리와 짧은 신음
    voice = saw(0.25, lambda t: 120 - 40 * t / 0.25)
    voice = bandpass(voice, 700.0, 3.0)
    voice = [v * math.sin(math.pi * i / len(voice)) for i, v in enumerate(voice)]
    out = []
    mix_into(out, hit, 0.0, 0.8)
    mix_into(out, voice, 0.02, 1.6)
    write("hurt", out, 0.8)

    # 무녀: 방울, 부채, 부적, 정화
    out = silence(0.1)
    for k in range(6):
        f0 = rng.uniform(2300.0, 3200.0)
        b = partials(1.2, f0, [1.0, 2.32, 4.25, 6.63], [rng.uniform(3, 6), 7.0, 11.0, 15.0], [1.0, 0.5, 0.3, 0.2])
        mix_into(out, b, k * 0.06 + rng.uniform(0, 0.03), rng.uniform(0.5, 1.0))
    write("bell_2p", reverb(out, room=0.86, wet=0.35, tail=1.0))

    n = int(0.2 * SR)
    fan = bandpass(noise(n, rng), lambda t: 1900 - 1300 * t / 0.2, 1.3)
    fan = [v * math.sin(math.pi * i / n) * (0.7 + 0.3 * math.sin(TAU * 38 * i / SR)) for i, v in enumerate(fan)]
    write("fan", fan, 0.65)

    paper = apply_env(bandpass(noise(int(0.07 * SR), rng), 2500.0, 1.0), env_exp(int(0.07 * SR), 50.0))
    chime = partials(1.0, 1567.0, [1.0, 1.5, 2.0], [3.5, 5.0, 7.0], [0.6, 0.3, 0.2])
    out = []
    mix_into(out, paper, 0.0, 1.0)
    mix_into(out, chime, 0.03, 0.8)
    write("talisman", reverb(out, room=0.8, wet=0.3, tail=0.6), 0.8)

    out = silence(2.0)
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.5]):
        tone = []
        for i in range(int(1.9 * SR)):
            t = i / SR
            a = min(1.0, t / 0.18) * math.exp(-1.6 * t) * (0.8 + 0.2 * math.sin(TAU * 6.0 * t + k))
            tone.append(math.sin(TAU * f * t) * a)
        mix_into(out, tone, k * 0.05, 0.5 / (1 + k * 0.3))
    write("purify", reverb(out, room=0.9, wet=0.45, tail=1.0))

    out = []
    for k, f in enumerate([660.0, 880.0, 1320.0]):
        mix_into(out, partials(0.8, f, [1.0, 2.0], [4.0, 7.0], [0.6, 0.2]), k * 0.13)
    write("revive", reverb(out, room=0.8, wet=0.3, tail=0.6), 0.75)


# ---------------------------------------------------------------- 적

def gen_enemy():
    rng = random.Random(23)
    write("enemy_step", step(rng, cut=420.0, thump=55.0, length=0.2), 0.9)
    write("enemy_step_light", step(rng, cut=900.0, thump=90.0, length=0.05), 0.25)

    # 숨소리: 들이쉬고 내쉰다
    n = int(1.4 * SR)
    br = bandpass(noise(n, rng), 850.0, 0.9)
    shape = []
    for i in range(n):
        t = i / SR
        if t < 0.55:
            a = math.sin(math.pi * t / 0.55) * 0.6
        elif t < 0.65:
            a = 0.0
        else:
            a = math.sin(math.pi * (t - 0.65) / 0.75)
        shape.append(a)
    write("breath", apply_env(br, shape), 0.5)

    v = saw(0.3, lambda t: 92 + 18 * t / 0.3)
    v = bandpass(v, 620.0, 2.5)
    v = [x * math.sin(math.pi * i / len(v)) for i, x in enumerate(v)]
    write("grunt", v, 0.7)

    # 칼 뽑는 소리: 쇠가 칼집을 긁고 나와 '챙'
    n = int(0.36 * SR)
    scrape = bandpass(noise(n, rng), lambda t: 3800 + 2400 * t / 0.36, 6.0)
    scrape = [x * (i / n) ** 0.7 for i, x in enumerate(scrape)]
    ting = partials(0.6, 3100.0, [1.0, 2.55], [7.0, 11.0], [0.7, 0.35])
    out = []
    mix_into(out, scrape, 0.0, 1.0)
    mix_into(out, ting, 0.33, 0.9)
    write("sword_draw", out, 0.85)

    # 요괴가 덤비기 전 쉿 소리
    n = int(0.45 * SR)
    hiss = bandpass(noise(n, rng), 3600.0, 1.5)
    hiss = [x * (i / n) * (0.6 + 0.4 * math.sin(TAU * 26 * i / SR)) for i, x in enumerate(hiss)]
    write("yokai_hiss", hiss, 0.75)

    n = int(0.45 * SR)
    fall = apply_env(lowpass(noise(n, rng), 320.0), env_exp(n, 9.0))
    mix_into(fall, sine_sweep(0.45, 70.0, 40.0, 8.0), 0.0, 0.8)
    write("enemy_die", fall, 0.8)

    # 북: 큰 가죽북. 낮게 꺼지는 울림과 긴 잔향
    boom = sine_sweep(2.0, 82.0, 50.0, 2.6, curve=0.25)
    over = partials(1.0, 140.0, [1.0, 1.59], [6.0, 9.0], [0.5, 0.3])
    att = apply_env(lowpass(noise(int(0.03 * SR), rng), 1500.0), env_exp(int(0.03 * SR), 80.0))
    out = []
    mix_into(out, boom, 0.0, 1.0)
    mix_into(out, over, 0.0, 0.8)
    mix_into(out, att, 0.0, 1.0)
    write("drum", reverb(out, room=0.9, wet=0.35, tail=1.2))


# ---------------------------------------------------------------- 새 요괴 다섯

def gen_yokai():
    rng = random.Random(53)

    # 도깨비: 방망이를 치켜들 때 으르렁, 눈치챘을 때 낮은 웃음, 내려칠 때 쿵
    n = int(0.46 * SR)
    growl = saw(0.46, lambda t: 64.0 + 60.0 * (t / 0.46) ** 1.4, rng, 0.08)
    growl = bandpass(growl, lambda t: 380.0 + 300.0 * t / 0.46, 1.3)
    breath = bandpass(noise(n, rng), 700.0, 0.8)
    out = []
    mix_into(out, growl, 0.0, 1.0)
    mix_into(out, breath, 0.0, 0.35)
    out = [x * min(1.0, (i / n) * 1.6) ** 1.2 * (0.75 + 0.25 * math.sin(TAU * 18 * i / SR)) for i, x in enumerate(out)]
    write("dokkaebi_roar", fade_tail(out), 0.85)

    out = []
    for k in range(3):
        f0 = 128.0 - 14.0 * k
        v = saw(0.13, lambda t, f0=f0: f0 * (1.0 + 0.3 * math.exp(-30.0 * t)), rng, 0.04)
        v = bandpass(v, 650.0 - 60.0 * k, 2.0)
        v = [x * math.sin(math.pi * i / len(v)) for i, x in enumerate(v)]
        mix_into(out, v, 0.17 * k, 1.0 - 0.15 * k)
    write("dokkaebi_laugh", reverb(out, room=0.8, wet=0.25, tail=0.4), 0.7)

    thud = sine_sweep(0.7, 92.0, 38.0, 6.0, curve=0.4)
    crack = partials(0.4, 310.0, [1.0, 2.31, 3.72], [16.0, 22.0, 30.0], [0.7, 0.45, 0.3])
    n = int(0.12 * SR)
    burst = apply_env(lowpass(noise(n, rng), 1100.0), env_exp(n, 40.0))
    out = []
    mix_into(out, thud, 0.0, 1.0)
    mix_into(out, crack, 0.0, 0.8)
    mix_into(out, burst, 0.0, 0.9)
    write("club_smash", reverb(out, room=0.86, wet=0.3, tail=0.8))

    # 창귀: 덤비기 전 길게 우는 소리, 떠돌 때 낮게 앓는 소리
    n = int(0.5 * SR)
    wail = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 480.0 + 520.0 * (t / 0.5) ** 0.8 + 18.0 * math.sin(TAU * 6.5 * t)
        ph += TAU * f / SR
        wail.append(math.sin(ph) + 0.3 * math.sin(2.0 * ph))
    air = bandpass(noise(n, rng), 1800.0, 1.2)
    out = []
    mix_into(out, wail, 0.0, 0.7)
    mix_into(out, air, 0.0, 0.5)
    out = [x * min(1.0, i / n * 2.2) for i, x in enumerate(out)]
    write("wraith_wail", reverb(fade_tail(out), room=0.9, wet=0.4, tail=0.8), 0.8)

    n = int(1.1 * SR)
    moan_air = bandpass(noise(n, rng), 420.0, 1.6)
    moan = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 205.0 - 30.0 * t + 6.0 * math.sin(TAU * 4.0 * t)
        ph += TAU * f / SR
        moan.append(math.sin(ph))
    out = []
    mix_into(out, moan_air, 0.0, 0.8)
    mix_into(out, moan, 0.0, 0.35)
    out = [x * math.sin(math.pi * i / n) for i, x in enumerate(out)]
    write("wraith_moan", reverb(out, room=0.9, wet=0.4, tail=0.6), 0.5)

    # 여우불: 짧게 두 번 캥캥, 불 뱉는 소리, 불씨가 타닥이는 소리
    out = []
    for k in range(2):
        v = []
        ph = 0.0
        m = int(0.085 * SR)
        for i in range(m):
            t = i / SR
            f = 1150.0 + 700.0 * math.sin(math.pi * t / 0.085) - 200.0 * k
            ph += TAU * f / SR
            v.append((math.sin(ph) + 0.4 * math.sin(2 * ph) + 0.2 * math.sin(3 * ph)) * math.sin(math.pi * i / m))
        mix_into(out, v, 0.15 * k, 1.0)
    write("fox_yip", reverb(out, room=0.75, wet=0.2, tail=0.3), 0.75)

    n = int(0.4 * SR)
    whoosh = bandpass(noise(n, rng), lambda t: 500.0 + 2600.0 * (t / 0.4), 1.4)
    whoosh = [x * math.sin(math.pi * i / n) ** 0.6 for i, x in enumerate(whoosh)]
    for _ in range(14):
        at = rng.uniform(0.0, 0.36)
        c = highpass(apply_env(noise(int(0.004 * SR), rng), env_exp(int(0.004 * SR), 900.0)), 2000.0)
        mix_into(whoosh, c, at, rng.uniform(0.6, 1.2))
    write("fox_fire", whoosh, 0.75)

    out = silence(0.14)
    for _ in range(5):
        at = rng.uniform(0.0, 0.12)
        c = highpass(apply_env(noise(int(0.003 * SR), rng), env_exp(int(0.003 * SR), 1200.0)), 2400.0)
        mix_into(out, c, at, rng.uniform(0.5, 1.0))
    write("fire_crackle", out, 0.5)

    n = int(0.3 * SR)
    pop = apply_env(bandpass(noise(n, rng), lambda t: 1600.0 - 1200.0 * t / 0.3, 1.0), env_exp(n, 14.0))
    write("fire_pop", reverb(pop, room=0.7, wet=0.2, tail=0.3), 0.65)

    # 왕거미: 덤비기 전 쉭쉭, 가만히 있을 때 딸깍, 줄 타고 떨어지는 소리
    n = int(0.44 * SR)
    hiss = bandpass(noise(n, rng), 5200.0, 1.8)
    hiss = [x * (i / n) ** 0.8 * (0.55 + 0.45 * (1 if math.sin(TAU * 34 * i / SR) > 0 else -1) * 0.8) for i, x in enumerate(hiss)]
    write("spider_hiss", hiss, 0.7)

    out = silence(0.2)
    for k in range(3):
        c = bandpass(apply_env(noise(int(0.006 * SR), rng), env_exp(int(0.006 * SR), 700.0)), 3400.0 + 300.0 * k, 3.0)
        mix_into(out, c, 0.05 * k, 1.0)
    write("spider_click", out, 0.55)

    n = int(0.34 * SR)
    zipn = bandpass(noise(n, rng), lambda t: 4200.0 - 3000.0 * t / 0.34, 5.0)
    zipn = [x * (0.4 + 0.6 * math.sin(math.pi * i / n)) * (0.7 + 0.3 * math.sin(TAU * 60 * i / SR)) for i, x in enumerate(zipn)]
    write("silk_zip", fade_tail(zipn), 0.7)

    # 땅귀: 땅속을 지나는 부스럭, 튀어나오기 전 우르릉, 흙을 터뜨리는 소리
    n = int(0.32 * SR)
    crumb = lowpass(noise(n, rng), 600.0)
    crumb = [x * (0.3 + 0.7 * abs(math.sin(TAU * 11 * i / SR))) * math.sin(math.pi * i / n) for i, x in enumerate(crumb)]
    write("dirt_crumble", crumb, 0.5)

    n = int(0.45 * SR)
    rum = lowpass(noise(n, rng), 180.0)
    out = []
    mix_into(out, rum, 0.0, 1.0)
    mix_into(out, sine_sweep(0.45, 42.0, 74.0, 0.0), 0.0, 0.6)
    out = [x * (i / n) ** 1.3 for i, x in enumerate(out)]
    write("dirt_rumble", fade_tail(out), 0.85)

    n = int(0.5 * SR)
    burst = apply_env(lowpass(noise(n, rng), lambda t: 2400.0 * math.exp(-6.0 * t) + 300.0), env_exp(n, 9.0))
    out = []
    mix_into(out, burst, 0.0, 1.0)
    mix_into(out, sine_sweep(0.4, 80.0, 40.0, 9.0), 0.0, 0.8)
    for _ in range(10):
        at = rng.uniform(0.05, 0.45)
        c = bandpass(apply_env(noise(int(0.005 * SR), rng), env_exp(int(0.005 * SR), 800.0)), rng.uniform(1800.0, 3600.0), 3.0)
        mix_into(out, c, at, rng.uniform(0.3, 0.7))
    write("dirt_burst", reverb(out, room=0.8, wet=0.25, tail=0.5))


# ---------------------------------------------------------------- 환경

def gen_env():
    rng = random.Random(37)
    # 풍경: 처마 끝 쇠 종
    out = []
    for k, f in enumerate([1180.0, 1480.0]):
        mix_into(out, partials(2.2, f, [1.0, 2.76, 5.4], [1.3, 2.6, 5.0], [1.0, 0.4, 0.2]), k * 0.24, 1.0 - 0.3 * k)
    write("chime", reverb(out, room=0.85, wet=0.35, tail=0.8), 0.75)

    plip = sine_sweep(0.12, 900.0, 1900.0, 40.0, curve=0.5)
    write("drip", reverb(plip, room=0.9, wet=0.45, tail=0.6), 0.6)

    # 장승 방울
    out = []
    for at in (0.0, 0.3):
        mix_into(out, partials(1.6, 1720.0, [1.0, 2.4, 4.1], [2.0, 3.5, 6.0], [1.0, 0.4, 0.2]), at)
    write("checkpoint_bell", reverb(out, room=0.85, wet=0.35, tail=0.8), 0.8)

    # 개울 (반복)
    n = int(6.5 * SR)
    base = noise(n, rng)
    a = bandpass(base, lambda t: 600 + 150 * math.sin(TAU * 0.31 * t), 0.8)
    b = bandpass(base, lambda t: 1800 + 400 * math.sin(TAU * 0.17 * t + 1.0), 1.2)
    out = [x * 0.7 + y * 0.4 for x, y in zip(a, b)]
    for _ in range(40):
        at = rng.uniform(0.0, 6.2)
        mix_into(out, sine_sweep(0.05, rng.uniform(500, 900), rng.uniform(1200, 2200), 50.0), at, 0.25)
    write("stream_loop", loopify(out), 0.5)

    # 빗소리 (반복)
    n = int(6.5 * SR)
    hiss = lowpass(highpass(noise(n, rng), 900.0), 6500.0)
    out = [v * 0.5 for v in hiss]
    for _ in range(420):
        at = rng.uniform(0.0, 6.4)
        d = apply_env(bandpass(noise(int(0.02 * SR), rng), rng.uniform(1500, 4500), 2.0), env_exp(int(0.02 * SR), 150.0))
        mix_into(out, d, at, rng.uniform(0.2, 0.7))
    write("rain_loop", loopify(out), 0.45)

    # 대숲 바람 (반복)
    n = int(8.5 * SR)
    gust = lambda t: 0.5 + 0.5 * math.sin(TAU * 0.13 * t) * math.sin(TAU * 0.07 * t + 0.4)
    wind = lowpass(noise(n, rng), lambda t: 250 + 350 * gust(t))
    wind = [v * (0.4 + 0.6 * gust(i / SR)) for i, v in enumerate(wind)]
    leaves = bandpass(noise(n, rng), 3000.0, 0.7)
    out = [w + l * 0.08 * gust(i / SR) for i, (w, l) in enumerate(zip(wind, leaves))]
    write("wind_loop", loopify(out), 0.4)

    # 천둥: 찢어지는 소리 뒤 길게 구르는 울림
    n = int(5.0 * SR)
    rumble = lowpass(noise(n, rng), lambda t: 120 + 200 * math.exp(-t))
    rumble = lowpass(rumble, 260.0)
    shape = []
    bumps = [(rng.uniform(0.2, 3.5), rng.uniform(0.3, 1.0)) for _ in range(7)]
    for i in range(n):
        t = i / SR
        e = math.exp(-0.7 * t) * min(1.0, t / 0.05)
        for bt, ba in bumps:
            e += ba * 0.5 * math.exp(-((t - bt) / 0.25) ** 2)
        shape.append(e)
    rumble = apply_env(rumble, shape)
    crack = apply_env(highpass(noise(int(0.25 * SR), rng), 1500.0), env_exp(int(0.25 * SR), 14.0))
    out = []
    mix_into(out, rumble, 0.0, 1.0)
    mix_into(out, normalize(crack, 0.25), 0.0, 1.0)
    write("thunder", out)


# ---------------------------------------------------------------- 대왕 요괴

def gen_boss():
    rng = random.Random(51)
    # 호령: 낮고 굵게 내지르는 외침 (깨어날 때, 호위를 부를 때)
    n = int(0.9 * SR)
    voice = saw(0.9, lambda t: 96.0 + 24.0 * math.sin(math.pi * min(1.0, t / 0.9)) - 20.0 * t, rng, 0.05)
    voice = bandpass(voice, lambda t: 520.0 + 180.0 * math.sin(math.pi * min(1.0, t / 0.9)), 1.4)
    rasp = bandpass(noise(n, rng), 900.0, 0.9)
    out = []
    mix_into(out, voice, 0.0, 1.0)
    mix_into(out, rasp, 0.0, 0.3)
    out = [x * min(1.0, i / (0.06 * SR)) * (0.8 + 0.2 * math.sin(TAU * 7 * i / SR)) for i, x in enumerate(out)]
    write("royal_roar", reverb(fade_tail(out), room=0.88, wet=0.3, tail=0.8), 0.9)

    # 화살이 날아오는 소리: 높은 바람 소리가 낮아지며 다가온다 (꽂히기 전 신호)
    n = int(0.6 * SR)
    whistle = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += TAU * (2600.0 - 1500.0 * (t / 0.6) ** 1.3) / SR
        whistle.append(math.sin(ph) * min(1.0, t / 0.4) ** 1.5)
    air = bandpass(noise(n, rng), lambda t: 3000.0 - 1500.0 * t / 0.6, 2.0)
    air = [x * min(1.0, (i / n) / 0.7) for i, x in enumerate(air)]
    out = []
    mix_into(out, whistle, 0.0, 0.5)
    mix_into(out, air, 0.0, 0.6)
    write("arrow_whistle", fade_tail(out), 0.55)

    # 화살이 땅에 꽂히는 소리
    thud = sine_sweep(0.18, 180.0, 90.0, 22.0, curve=0.5)
    n = int(0.05 * SR)
    tick = apply_env(highpass(noise(n, rng), 1800.0), env_exp(n, 90.0))
    out = []
    mix_into(out, thud, 0.0, 1.0)
    mix_into(out, tick, 0.0, 0.7)
    write("arrow_thud", fade_tail(out), 0.7)

    # 갑옷 발소리: 묵직한 걸음에 쇠미늘이 짤랑인다
    out = []
    mix_into(out, step(rng, cut=380.0, thump=50.0, length=0.22), 0.0, 1.0)
    mix_into(out, partials(0.25, 1900.0, [1.0, 1.37, 1.83], [26.0, 30.0, 36.0], [0.3, 0.22, 0.16]), 0.02, 0.5)
    write("armor_step", fade_tail(out), 0.85)

    # 큰칼이 바람을 가르는 소리
    n = int(0.45 * SR)
    swoosh = bandpass(noise(n, rng), lambda t: 300.0 + 900.0 * math.sin(math.pi * min(1.0, t / 0.45)), 1.2)
    swoosh = [x * math.sin(math.pi * i / n) ** 2 for i, x in enumerate(swoosh)]
    write("great_swing", swoosh, 0.8)

    # 내려찍기: 땅이 울리는 큰 쿵
    n = int(1.6 * SR)
    slam = apply_env(lowpass(noise(n, rng), 800.0), env_exp(n, 6.0))
    mix_into(slam, sine_sweep(1.6, 60.0, 38.0, 3.0), 0.0, 1.2)
    mix_into(slam, partials(1.2, 130.0, [1.0, 2.62, 3.95], [2.0, 3.0, 4.0], [0.5, 0.3, 0.2]), 0.0, 0.8)
    write("slam", reverb(slam, room=0.88, wet=0.3, tail=1.0))


# ---------------------------------------------------------------- 메뉴

def gen_ui():
    rng = random.Random(61)
    tick = partials(0.06, 1800.0, [1.0, 2.0], [80.0, 120.0], [0.5, 0.2])
    write("ui_move", tick, 0.45)
    sel = partials(0.3, 760.0, [1.0, 2.76], [30.0, 50.0], [1.0, 0.4])
    mix_into(sel, apply_env(highpass(noise(int(0.003 * SR), rng), 2000.0), env_exp(int(0.003 * SR), 500.0)), 0.0, 0.5)
    write("ui_select", reverb(sel, room=0.7, wet=0.2, tail=0.3), 0.6)
    back = partials(0.25, 520.0, [1.0, 2.76], [32.0, 55.0], [1.0, 0.4])
    write("ui_back", back, 0.5)

    # 귀울림: 큰 소리 뒤 삐- 하고 남는 소리
    n = int(2.8 * SR)
    out = []
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.05) * math.exp(-1.1 * t)
        out.append((math.sin(TAU * 5200 * t) + math.sin(TAU * 5207 * t)) * 0.5 * a)
    write("tinnitus", out, 0.22)


GROUPS = {"player": gen_player, "enemy": gen_enemy, "yokai": gen_yokai, "env": gen_env, "boss": gen_boss, "ui": gen_ui}

if __name__ == "__main__":
    import sys
    # 이름을 주면 그 묶음만 다시 만든다 (예: python3 tools/gen_sfx.py yokai)
    for name in (sys.argv[1:] or list(GROUPS)):
        GROUPS[name]()
    print("sfx done:", len([f for f in os.listdir(OUT) if f.endswith(".wav")]), "files")
