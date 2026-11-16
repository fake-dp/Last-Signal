#!/usr/bin/env python3
"""게임에 쓰는 모든 소리를 합성해서 assets/audio/ 에 WAV 로 만든다:  python3 tools/gen_audio.py

외부 음원을 받지 않는다 — 전부 이 스크립트가 만든 파형이라 라이선스 문제가 없다(임시 음원).
같은 씨앗으로 만들므로 다시 돌려도 같은 파일이 나온다. 실제 녹음 음원이 생기면 같은 파일 이름으로 바꾸면 된다.
소리 목록·버스·음량은 data/audio/sound_bank.tres (이 스크립트가 함께 만든다).
"""
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/audio"
SR = 44100
rng = np.random.default_rng(20261111)


# ---------- 파형 도구 ----------

def t(seconds, sr=SR):
    return np.arange(int(seconds * sr)) / sr


def noise(seconds, sr=SR):
    return rng.uniform(-1.0, 1.0, int(seconds * sr))


def band(signal, low, high, sr=SR):
    """FFT 로 low~high Hz 만 남긴다."""
    spectrum = np.fft.rfft(signal)
    freqs = np.fft.rfftfreq(len(signal), 1.0 / sr)
    gain = 1.0 / (1.0 + (freqs / max(high, 1.0)) ** 6)
    if low > 0:
        gain *= 1.0 - 1.0 / (1.0 + (freqs / low) ** 6)
    return np.fft.irfft(spectrum * gain, len(signal))


def decay(seconds, rate, sr=SR):
    return np.exp(-rate * t(seconds, sr))


def attack(signal, seconds, sr=SR):
    n = min(int(seconds * sr), len(signal))
    out = signal.copy()
    out[:n] *= np.linspace(0.0, 1.0, n)
    return out


def release(signal, seconds, sr=SR):
    n = min(int(seconds * sr), len(signal))
    out = signal.copy()
    out[-n:] *= np.linspace(1.0, 0.0, n)
    return out


def sweep(seconds, f0, f1, sr=SR):
    freq = np.linspace(f0, f1, int(seconds * sr))
    return np.sin(2 * np.pi * np.cumsum(freq) / sr)


def norm(signal, peak=0.9):
    m = np.max(np.abs(signal))
    return signal * (peak / m) if m > 0 else signal


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def seamless(signal, fade, sr=SR):
    """끝부분을 처음에 겹쳐 이음매 없는 반복 구간을 만든다."""
    n = int(fade * sr)
    body = signal[:-n].copy()
    ramp = np.linspace(0.0, 1.0, n)
    body[:n] = body[:n] * ramp + signal[-n:] * (1.0 - ramp)
    return body


def save(name, signal, sr=SR, peak=0.9):
    path = OUT / name
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (np.clip(norm(signal, peak), -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes(data.tobytes())
    return path


# ---------- 효과음 ----------

def gunshot(length, body_hz, crack_hz, tail, thump):
    crack = band(noise(length), 800, crack_hz) * decay(length, 55)
    body = band(noise(length), 80, body_hz) * decay(length, 14 / tail)
    low = sweep(length, thump, thump * 0.35) * decay(length, 22)
    return release(mix(crack * 0.9, body * 0.8, low * 0.9), 0.02)


def explosion():
    length = 1.6
    blast = band(noise(length), 20, 900) * decay(length, 3.2)
    low = sweep(length, 70, 28) * decay(length, 2.6)
    crack = band(noise(0.25), 500, 6000) * decay(0.25, 30)
    return release(mix(blast, low * 1.2, crack * 0.6), 0.2)


def growl(length, pitch, rough, vibrato):
    x = t(length)
    freq = pitch * (1.0 + 0.12 * np.sin(2 * np.pi * vibrato * x) + 0.05 * np.sin(2 * np.pi * 1.3 * x))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    voice = np.sign(np.sin(phase)) * 0.4 + np.sin(phase * 2.0) * 0.3 + np.sin(phase * 3.01) * 0.2
    breath = band(noise(length), 300, 2400) * rough
    shaped = band(voice + breath, 60, 2600) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * x) ** 2)
    return release(attack(shaped, 0.06), length * 0.4)


def tone(length, freq, rate, harmonics=(1.0,)):
    x = t(length)
    wave_sum = sum(a * np.sin(2 * np.pi * freq * (i + 1) * x) for i, a in enumerate(harmonics))
    return wave_sum * decay(length, rate)


def footstep():
    length = 0.16
    thud = sweep(length, 110, 55) * decay(length, 34)
    grit = band(noise(length), 900, 5000) * decay(length, 48)
    return mix(thud, grit * 0.35)


def sfx():
    files = {}
    files["fire_pistol"] = gunshot(0.32, 1500, 9000, 0.6, 170)
    files["fire_smg"] = gunshot(0.26, 1900, 10000, 0.45, 190)
    files["fire_rifle"] = gunshot(0.42, 1400, 9000, 0.9, 150)
    files["fire_shotgun"] = gunshot(0.6, 900, 6500, 1.4, 110)
    files["fire_dmr"] = gunshot(0.55, 1200, 8500, 1.3, 130)
    files["fire_sniper"] = gunshot(0.9, 900, 8000, 2.2, 95)
    files["fire_lmg"] = gunshot(0.36, 1100, 8000, 0.85, 125)
    files["fire_launcher"] = mix(sweep(0.3, 240, 70) * decay(0.3, 12), band(noise(0.3), 100, 1500) * decay(0.3, 16) * 0.5)
    files["enemy_shot"] = gunshot(0.4, 1300, 7000, 1.0, 140)
    files["dry_fire"] = mix(tone(0.06, 2400, 90), band(noise(0.06), 2000, 9000) * decay(0.06, 80) * 0.6)
    click_a = band(noise(0.05), 1500, 8000) * decay(0.05, 70)
    slide = band(noise(0.18), 600, 3500) * np.linspace(0.2, 1.0, int(0.18 * SR)) * 0.5
    files["reload"] = np.concatenate([click_a, np.zeros(int(0.22 * SR)), slide, np.zeros(int(0.12 * SR)), click_a * 1.2, tone(0.08, 900, 50) * 0.5])
    files["explosion"] = explosion()
    files["acid_splash"] = mix(band(noise(0.5), 500, 5000) * decay(0.5, 9), sweep(0.5, 900, 200) * decay(0.5, 12) * 0.3)
    files["impact_default"] = mix(band(noise(0.09), 1500, 9000) * decay(0.09, 60), tone(0.09, 420, 60) * 0.4)
    files["impact_flesh"] = mix(band(noise(0.12), 150, 1400) * decay(0.12, 40), sweep(0.12, 180, 90) * decay(0.12, 35) * 0.6)
    files["hit_tick"] = tone(0.05, 1800, 80, (1.0, 0.3))
    files["kill_tick"] = mix(tone(0.12, 1300, 30, (1.0, 0.4)), np.concatenate([np.zeros(int(0.05 * SR)), tone(0.1, 1950, 35)]))
    files["footstep_a"] = footstep()
    files["footstep_b"] = footstep()
    files["land"] = mix(sweep(0.25, 90, 40) * decay(0.25, 16), band(noise(0.25), 400, 3000) * decay(0.25, 26) * 0.4)
    files["player_hurt"] = mix(sweep(0.2, 200, 90) * decay(0.2, 18), band(noise(0.2), 200, 1800) * decay(0.2, 22) * 0.5)
    files["infected_growl"] = growl(1.1, 92, 0.25, 5.0)
    files["infected_attack"] = growl(0.5, 150, 0.5, 11.0)
    files["infected_death"] = growl(0.9, 80, 0.4, 3.0) * np.linspace(1.0, 0.3, int(0.9 * SR))
    shout = growl(0.35, 210, 0.15, 2.0)
    files["soldier_growl"] = np.concatenate([shout, np.zeros(int(0.08 * SR)), shout * 0.8])
    files["soldier_attack"] = files["enemy_shot"]
    files["soldier_death"] = growl(0.5, 170, 0.3, 1.0) * np.linspace(1.0, 0.2, int(0.5 * SR))
    screech = sweep(0.7, 900, 1700) * (0.5 + 0.5 * np.sin(2 * np.pi * 31 * t(0.7))) + band(noise(0.7), 1500, 7000) * 0.4
    files["creature_growl"] = release(attack(screech, 0.03), 0.3)
    files["creature_attack"] = release(sweep(0.35, 1500, 600) + band(noise(0.35), 800, 6000) * 0.5, 0.15)
    files["creature_death"] = release(sweep(0.9, 1300, 250) * (0.5 + 0.5 * np.sin(2 * np.pi * 23 * t(0.9))), 0.5)
    files["boss_roar"] = mix(growl(1.8, 55, 0.5, 3.0), band(noise(1.8), 30, 300) * decay(1.8, 1.5))
    files["alert_sting"] = mix(tone(0.5, 440, 5, (1.0, 0.5, 0.25)), tone(0.5, 466, 5, (1.0, 0.5)))
    files["ui_click"] = tone(0.04, 1100, 90, (1.0, 0.3))
    files["ui_confirm"] = np.concatenate([tone(0.07, 880, 35), tone(0.12, 1320, 25)])
    files["pickup"] = np.concatenate([tone(0.06, 990, 40), tone(0.06, 1320, 40), tone(0.14, 1650, 20)])
    files["objective_done"] = np.concatenate([tone(0.14, 660, 12, (1.0, 0.4)), tone(0.3, 990, 7, (1.0, 0.4))])
    files["stage_clear"] = np.concatenate([tone(0.22, 523, 6, (1.0, 0.5)), tone(0.22, 659, 6, (1.0, 0.5)), tone(0.7, 784, 3, (1.0, 0.5, 0.2))])
    files["stage_fail"] = np.concatenate([tone(0.35, 311, 5, (1.0, 0.6)), tone(0.9, 208, 3, (1.0, 0.6, 0.3))])
    static = band(noise(0.35), 900, 4200) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 47 * t(0.35))))
    files["radio_static"] = release(attack(mix(static * 0.7, tone(0.05, 1500, 60)), 0.01), 0.08)
    files["hazard_steam"] = release(attack(band(noise(1.6), 1800, 9000), 0.15), 0.6)
    buzz = np.sign(np.sin(2 * np.pi * 100 * t(1.2))) * (0.5 + 0.5 * rng.uniform(0, 1, int(1.2 * SR)) ** 4)
    files["hazard_electric"] = release(attack(band(buzz, 80, 5000), 0.02), 0.3)
    for name, data in files.items():
        save(f"sfx/{name}.wav", data)
    return sorted(files)


# ---------- 반복 재생(환경음·음악) ----------

LOOP_SR = 22050


def pad(seconds, notes, sr=LOOP_SR):
    x = t(seconds, sr)
    out = np.zeros(len(x))
    for i, freq in enumerate(notes):
        for detune in (-0.4, 0.0, 0.5):
            lfo = 0.6 + 0.4 * np.sin(2 * np.pi * (0.05 + 0.013 * i) * x + i)
            out += np.sin(2 * np.pi * (freq + detune) * x) * lfo
    return out


def loops():
    names = []
    fade = 2.0
    length = 16.0 + fade
    # 환경음
    wind = band(noise(length, LOOP_SR), 60, 700, LOOP_SR) * (0.55 + 0.45 * np.sin(2 * np.pi * 0.11 * t(length, LOOP_SR)) ** 2)
    whistle = band(noise(length, LOOP_SR), 900, 1500, LOOP_SR) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.07 * t(length, LOOP_SR) + 1.0)) ** 3 * 0.35
    save("ambient/amb_wind.wav", seamless(wind + whistle, fade, LOOP_SR), LOOP_SR, 0.7)
    forest = band(noise(length, LOOP_SR), 200, 2600, LOOP_SR) * (0.5 + 0.3 * np.sin(2 * np.pi * 0.09 * t(length, LOOP_SR)))
    save("ambient/amb_forest.wav", seamless(forest, fade, LOOP_SR), LOOP_SR, 0.5)
    rumble = band(noise(length, LOOP_SR), 25, 180, LOOP_SR)
    siren = np.sin(2 * np.pi * np.cumsum(520 + 90 * np.sin(2 * np.pi * 0.25 * t(length, LOOP_SR))) / LOOP_SR)
    siren *= np.clip(np.sin(2 * np.pi * (1.0 / 16.0) * t(length, LOOP_SR)), 0.0, 1.0) ** 6 * 0.06
    save("ambient/amb_city_night.wav", seamless(rumble + band(siren, 300, 1200, LOOP_SR), fade, LOOP_SR), LOOP_SR, 0.6)
    x = t(length, LOOP_SR)
    hum = sum(np.sin(2 * np.pi * 50 * k * x) / k for k in (1, 2, 3, 5)) * 0.25
    air = band(noise(length, LOOP_SR), 300, 4000, LOOP_SR) * 0.35
    save("ambient/amb_lab_hum.wav", seamless(hum + air, fade, LOOP_SR), LOOP_SR, 0.5)
    names += ["amb_wind", "amb_forest", "amb_city_night", "amb_lab_hum"]

    # 음악: 평소의 낮은 패드, 전투의 맥박, 타이틀
    calm = pad(length, [73.42, 110.0, 146.83, 220.0])  # D2 A2 D3 A3
    save("music/music_calm.wav", seamless(band(calm, 40, 1500, LOOP_SR), fade, LOOP_SR), LOOP_SR, 0.6)
    beat = 60.0 / 120.0
    x = t(length, LOOP_SR)
    pulse_env = np.exp(-9.0 * np.mod(x, beat / 2.0))
    bass = np.sin(2 * np.pi * 55.0 * x) * pulse_env + 0.5 * np.sin(2 * np.pi * 110.0 * x) * pulse_env
    tick = band(noise(length, LOOP_SR), 3000, 9000, LOOP_SR) * np.exp(-60.0 * np.mod(x + beat / 2.0, beat)) * 0.35
    kick = np.sin(2 * np.pi * 48.0 * x) * np.exp(-14.0 * np.mod(x, beat * 2.0)) * 0.9
    tension = pad(length, [82.41, 87.31]) * 0.12  # E2 와 F2 의 불협
    save("music/music_combat.wav", seamless(bass * 0.7 + tick + kick + tension, fade, LOOP_SR), LOOP_SR, 0.75)
    title = pad(length, [73.42, 110.0, 174.61, 220.0, 293.66])  # Dm
    bell_times = [2.0, 6.0, 10.0, 13.0]
    bells = np.zeros(len(x))
    for i, start in enumerate(bell_times):
        n0 = int(start * LOOP_SR)
        bell = tone(3.0, [587.33, 440.0, 698.46, 523.25][i], 1.6, (1.0, 0.3, 0.1))
        bell = np.interp(np.arange(int(3.0 * LOOP_SR)) * (SR / LOOP_SR), np.arange(len(bell)), bell)
        bells[n0:n0 + len(bell)] += bell[:len(bells) - n0] * 3.0
    save("music/music_title.wav", seamless(band(title, 40, 1800, LOOP_SR) + bells, fade, LOOP_SR), LOOP_SR, 0.6)
    names += ["music_calm", "music_combat", "music_title"]
    return names


# ---------- 소리 목록(SoundBank) ----------

# id → (파일들, 버스, 음량 dB, 음높이 흔들림, 3D 최대 거리)
ENTRIES = {
    "enemy_shot": (["enemy_shot"], "Gunfire", -4.0, 0.06, 90.0),
    "explosion": (["explosion"], "Gunfire", 0.0, 0.08, 120.0),
    "acid_splash": (["acid_splash"], "Enemies", -4.0, 0.1, 50.0),
    "impact_default": (["impact_default"], "Gunfire", -12.0, 0.2, 35.0),
    "impact_flesh": (["impact_flesh"], "Gunfire", -9.0, 0.2, 35.0),
    "hit_tick": (["hit_tick"], "UI", -10.0, 0.0, 0.0),
    "kill_tick": (["kill_tick"], "UI", -7.0, 0.0, 0.0),
    "footstep": (["footstep_a", "footstep_b"], "Ambient", -16.0, 0.12, 0.0),
    "land": (["land"], "Ambient", -10.0, 0.08, 0.0),
    "player_hurt": (["player_hurt"], "UI", -6.0, 0.08, 0.0),
    "infected_growl": (["infected_growl"], "Enemies", -8.0, 0.2, 40.0),
    "infected_attack": (["infected_attack"], "Enemies", -4.0, 0.15, 40.0),
    "infected_death": (["infected_death"], "Enemies", -6.0, 0.15, 40.0),
    "soldier_growl": (["soldier_growl"], "Enemies", -8.0, 0.12, 50.0),
    "soldier_attack": (["soldier_attack"], "Gunfire", -4.0, 0.06, 90.0),
    "soldier_death": (["soldier_death"], "Enemies", -6.0, 0.12, 50.0),
    "creature_growl": (["creature_growl"], "Enemies", -9.0, 0.2, 50.0),
    "creature_attack": (["creature_attack"], "Enemies", -5.0, 0.15, 45.0),
    "creature_death": (["creature_death"], "Enemies", -6.0, 0.15, 45.0),
    "boss_roar": (["boss_roar"], "Enemies", -2.0, 0.05, 0.0),
    "alert_sting": (["alert_sting"], "UI", -6.0, 0.0, 0.0),
    "ui_click": (["ui_click"], "UI", -12.0, 0.0, 0.0),
    "ui_confirm": (["ui_confirm"], "UI", -9.0, 0.0, 0.0),
    "pickup": (["pickup"], "UI", -8.0, 0.0, 0.0),
    "objective_done": (["objective_done"], "UI", -7.0, 0.0, 0.0),
    "stage_clear": (["stage_clear"], "UI", -5.0, 0.0, 0.0),
    "stage_fail": (["stage_fail"], "UI", -5.0, 0.0, 0.0),
    "radio_static": (["radio_static"], "Radio", -8.0, 0.05, 0.0),
    "hazard_steam": (["hazard_steam"], "Ambient", -4.0, 0.05, 40.0),
    "hazard_electric": (["hazard_electric"], "Ambient", -4.0, 0.05, 40.0),
}
LOOPS = {
    "amb_wind": "ambient", "amb_forest": "ambient", "amb_city_night": "ambient", "amb_lab_hum": "ambient",
    "music_calm": "music", "music_combat": "music", "music_title": "music",
}


def write_bank():
    ext, subs, ids = [], [], {}

    def stream(folder, name):
        key = f"{folder}/{name}"
        if key not in ids:
            ids[key] = f"a{len(ids) + 1}"
            ext.append(f'[ext_resource type="AudioStream" path="res://assets/audio/{key}.wav" id="{ids[key]}"]')
        return f'ExtResource("{ids[key]}")'

    entry_refs = []
    for sound_id, (names, bus, volume, pitch, distance) in ENTRIES.items():
        streams = ", ".join(stream("sfx", n) for n in names)
        subs.append(f'[sub_resource type="Resource" id="e_{sound_id}"]\nscript = ExtResource("s_entry")\n'
                    f'id = &"{sound_id}"\nstreams = Array[AudioStream]([{streams}])\nbus = &"{bus}"\n'
                    f'volume_db = {volume}\npitch_variation = {pitch}\nmax_distance = {distance}\n')
        entry_refs.append(f'SubResource("e_{sound_id}")')
    for sound_id, folder in LOOPS.items():
        bus = "Music" if folder == "music" else "Ambient"
        subs.append(f'[sub_resource type="Resource" id="e_{sound_id}"]\nscript = ExtResource("s_entry")\n'
                    f'id = &"{sound_id}"\nstreams = Array[AudioStream]([{stream(folder, sound_id)}])\nbus = &"{bus}"\n'
                    f'volume_db = {-6.0 if folder == "music" else -10.0}\nlooping = true\n')
        entry_refs.append(f'SubResource("e_{sound_id}")')
    out = ['[gd_resource type="Resource" script_class="SoundBank" format=3]', "",
           '[ext_resource type="Script" path="res://scripts/audio/sound_bank.gd" id="s_bank"]',
           '[ext_resource type="Script" path="res://scripts/audio/sound_entry.gd" id="s_entry"]',
           *ext, "", "\n".join(subs), "[resource]", 'script = ExtResource("s_bank")',
           f'entries = Array[ExtResource("s_entry")]([{", ".join(entry_refs)}])',
           'chapter_ambience = {1: &"amb_city_night", 2: &"amb_forest", 3: &"amb_lab_hum"}',
           'dark_ambience = &"amb_lab_hum"',
           'indoor_ambiences = Array[StringName]([&"amb_lab_hum"])',
           'music_calm = &"music_calm"', 'music_combat = &"music_combat"', 'music_title = &"music_title"',
           "music_fade_speed = 0.5", "calm_volume_db = -4.0", "radio_duck_db = -8.0", "duck_speed = 24.0",
           "reverb_room_size = 0.55", "reverb_wet = 0.22",
           "growl_interval_min = 4.0", "growl_interval_max = 10.0", "growl_max_distance = 35.0",
           "alert_sting_cooldown = 4.0", "impact_min_interval = 0.03", ""]
    target = ROOT / "data/audio/sound_bank.tres"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("\n".join(out), encoding="utf-8")


if __name__ == "__main__":
    made = sfx() + loops()
    write_bank()
    total = sum(p.stat().st_size for p in OUT.rglob("*.wav"))
    print(f"{len(made)} 개, {total / 1e6:.1f} MB → assets/audio, data/audio/sound_bank.tres")
