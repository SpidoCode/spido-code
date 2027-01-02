#!/usr/bin/env python3
"""
Generador procedural de audio 100% original y libre de derechos para SpidoCode.
Produce archivos WAV PCM 16-bit organizados en res://sonidos/.
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 44100
TAU = math.tau

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SONIDOS_DIR = os.path.join(ROOT_DIR, "sonidos")


def clamp(val: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if val < lo else (hi if val > hi else val)


def soft_clip(val: float, drive: float = 1.4) -> float:
    return math.tanh(val * drive) / math.tanh(drive)


def adsr(t: float, dur: float, a: float, d: float, s: float, r: float) -> float:
    if t < 0.0 or t >= dur:
        return 0.0
    if a > 0.0 and t < a:
        return t / a
    rel_start = max(a + d, dur - r)
    if t >= rel_start:
        rem = max(0.0, dur - t)
        return (rem / max(1e-5, dur - rel_start)) * s
    if d > 0.0 and t < a + d:
        prog = (t - a) / d
        return 1.0 - (1.0 - s) * prog
    return s


def save_wav(rel_path: str, samples: list[float], sample_rate: int = SAMPLE_RATE) -> None:
    full_path = os.path.join(SONIDOS_DIR, rel_path)
    os.makedirs(os.path.dirname(full_path), exist_ok=True)
    # Normalización suave anti-clipping manteniendo rango dinámico
    peak = max((abs(x) for x in samples), default=0.0)
    scale = 0.92 / peak if peak > 0.92 else 1.0
    pcm = bytearray(len(samples) * 2)
    for i, s in enumerate(samples):
        val = int(clamp(s * scale) * 32767.0)
        struct.pack_into("<h", pcm, i * 2, val)
    with wave.open(full_path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm)
    print(f"Generado: sonidos/{rel_path} ({len(samples) / sample_rate:.2f}s)")


def synth_loop_crossfade(total_dur: float, xfade_dur: float, sample_fn) -> list[float]:
    """Genera audio más largo y realiza crossfade en los extremos para loop sin saltos."""
    n_total = int(total_dur * SAMPLE_RATE)
    n_xfade = int(xfade_dur * SAMPLE_RATE)
    raw = [sample_fn(i / SAMPLE_RATE) for i in range(n_total + n_xfade)]
    out = raw[:n_total]
    for i in range(n_xfade):
        alpha = 0.5 - 0.5 * math.cos(math.pi * i / n_xfade)
        tail = raw[n_total + i]
        head = out[i]
        out[i] = tail * (1.0 - alpha) + head * alpha
    return out


# ==============================================================================
# 1. MÚSICA AMBIENTAL (sin copyright, loop perfecto)
# ==============================================================================

def generar_musica_asteroide() -> None:
    # Progresión espacial cálida en Re Dórico / Fa Lidio: Dm9 -> Bbmaj7 -> C6 -> Am7
    acordes = [
        (146.83, 220.00, 261.63, 329.63),  # Dm9 (D3, A3, C4, E4)
        (116.54, 174.61, 220.00, 293.66),  # Bbmaj7
        (130.81, 196.00, 220.00, 329.63),  # C6
        (110.00, 164.81, 196.00, 261.63),  # Am7
    ]
    arpegio_notas = [587.33, 659.25, 523.25, 440.00, 587.33, 698.46, 659.25, 440.00]
    dur = 24.0
    rng = random.Random(42)
    shimmer_phases = [rng.uniform(0.0, TAU) for _ in range(4)]

    def sample(t: float) -> float:
        compas_dur = 6.0
        idx = int(t // compas_dur) % len(acordes)
        next_idx = (idx + 1) % len(acordes)
        local_t = t % compas_dur
        # Transición suave entre acordes en los últimos 1.2s
        blend = 0.0
        if local_t > compas_dur - 1.2:
            blend = (local_t - (compas_dur - 1.2)) / 1.2
            blend = 0.5 - 0.5 * math.cos(math.pi * blend)

        pad = 0.0
        c_cur = acordes[idx]
        c_nxt = acordes[next_idx]
        lfo = 0.78 + 0.22 * math.sin(TAU * t / 12.0)
        for v in range(4):
            f = c_cur[v] * (1.0 - blend) + c_nxt[v] * blend
            # Calidez tipo pad analógico suave (fundamental + 2da armónica sutil + detune)
            w = (
                math.sin(TAU * f * t + shimmer_phases[v]) * 0.55
                + math.sin(TAU * (f * 1.003) * t) * 0.30
                + math.sin(TAU * (f * 2.0) * t) * (0.08 + 0.05 * math.sin(TAU * 0.25 * t + v))
            )
            pad += w * (0.14 if v == 0 else 0.085)

        # Pulso de bajo cálido cada 1.5s
        beat_t = t % 1.5
        bass_f = c_cur[0] * 0.5
        bass = math.sin(TAU * bass_f * t) * math.exp(-2.6 * beat_t) * (1.0 - math.exp(-35.0 * beat_t)) * 0.14

        # Notas cristalinas espaciales espaciadas (cada 0.75s, saltando algunas para respirar)
        step = int(t // 0.75)
        step_t = t % 0.75
        bell = 0.0
        if step % 4 != 3:
            nf = arpegio_notas[step % len(arpegio_notas)]
            env = math.exp(-5.2 * step_t) * (1.0 - math.exp(-90.0 * step_t))
            bell = (math.sin(TAU * nf * step_t) + 0.22 * math.sin(TAU * nf * 2.0 * step_t)) * env * 0.065

        return soft_clip((pad * lfo + bass + bell) * 0.85, 1.1)

    samples = synth_loop_crossfade(dur, 2.5, sample)
    save_wav("musica/ambiente_asteroide.wav", samples)


def generar_musica_menu() -> None:
    acordes = [
        (130.81, 196.00, 246.94, 293.66),  # Cmaj9
        (110.00, 164.81, 220.00, 261.63),  # Am7
        (174.61, 220.00, 261.63, 329.63),  # Fmaj7
        (146.83, 196.00, 246.94, 293.66),  # G6/D
    ]
    dur = 16.0

    def sample(t: float) -> float:
        compas_dur = 4.0
        idx = int(t // compas_dur) % len(acordes)
        next_idx = (idx + 1) % len(acordes)
        local_t = t % compas_dur
        blend = 0.0
        if local_t > compas_dur - 1.0:
            blend = 0.5 - 0.5 * math.cos(math.pi * ((local_t - (compas_dur - 1.0)) / 1.0))

        c_cur = acordes[idx]
        c_nxt = acordes[next_idx]
        pad = 0.0
        for v in range(4):
            f = c_cur[v] * (1.0 - blend) + c_nxt[v] * blend
            pad += (
                math.sin(TAU * f * t) * 0.65
                + math.sin(TAU * (f * 1.0025) * t) * 0.35
            ) * (0.11 if v == 0 else 0.075)

        resp = 0.75 + 0.25 * math.sin(TAU * t / 8.0)
        # Destello armónico muy suave cada 2s
        sp_t = t % 2.0
        sparkle_f = c_cur[3] * 2.0
        sparkle = math.sin(TAU * sparkle_f * sp_t) * math.exp(-4.5 * sp_t) * (1.0 - math.exp(-60.0 * sp_t)) * 0.045
        return soft_clip((pad * resp + sparkle) * 0.85, 1.05)

    samples = synth_loop_crossfade(dur, 2.0, sample)
    save_wav("musica/ambiente_menu.wav", samples)


# ==============================================================================
# 2. SPID: MOVIMIENTO
# ==============================================================================

def generar_movimiento() -> None:
    rng = random.Random(101)

    # Paso servo + pisada ligera sobre roca espacial
    dur_paso = 0.115
    paso = []
    for i in range(int(dur_paso * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        # Micro servo descendente rápido
        f_servo = 540.0 - 260.0 * (t / dur_paso)
        servo = math.sin(TAU * f_servo * t) * math.exp(-34.0 * t) * 0.28
        # Impacto acolchado grave en el suelo
        thump = math.sin(TAU * (135.0 - 55.0 * t / dur_paso) * t) * math.exp(-42.0 * t) * 0.42
        # Textura granulada breve (regolito)
        gravel = (rng.uniform(-1.0, 1.0)) * math.exp(-65.0 * t) * 0.12
        env = min(1.0, t * 220.0)
        paso.append(soft_clip((servo + thump + gravel) * env, 1.3))
    save_wav("spid/movimiento/paso_servo.wav", paso)

    # Giro servo suave (cuando Spid cambia de orientación)
    dur_giro = 0.135
    giro = []
    for i in range(int(dur_giro * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = adsr(t, dur_giro, 0.015, 0.05, 0.45, 0.055)
        f = 340.0 + 220.0 * math.sin(math.pi * t / dur_giro)
        # FM suave mecánica
        mod = math.sin(TAU * 48.0 * t) * 18.0
        w = math.sin(TAU * (f + mod) * t) * 0.30 + math.sin(TAU * (f * 2.0) * t) * 0.09
        giro.append(w * env)
    save_wav("spid/movimiento/giro_servo.wav", giro)


# ==============================================================================
# 3. SPID: MINADO Y MINERALES
# ==============================================================================

def generar_minado() -> None:
    rng = random.Random(202)

    # Pulso mecánico del taladro (se repite rítmicamente durante el minado)
    dur_pulso = 0.22
    pulso = []
    for i in range(int(dur_pulso * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = adsr(t, dur_pulso, 0.008, 0.08, 0.35, 0.09)
        f_base = 165.0 - 35.0 * (t / dur_pulso)
        mod = math.sin(TAU * 42.0 * t) * 45.0
        drill = math.sin(TAU * (f_base + mod) * t) * 0.38
        bite = math.sin(TAU * 920.0 * t) * math.exp(-48.0 * t) * 0.22
        grit = rng.uniform(-1.0, 1.0) * math.exp(-26.0 * t) * 0.14
        pulso.append(soft_clip((drill + bite + grit) * env, 1.5))
    save_wav("spid/minado/taladro_pulso.wav", pulso)

    # Roturas cristalinas diferenciadas por rareza (verde=1, morado=3, azul=5)
    configs = [
        ("spid/minado/rotura_verde.wav", 0.32, [523.25, 659.25, 783.99], 0.22),
        ("spid/minado/rotura_morado.wav", 0.38, [587.33, 739.99, 880.00, 1174.66], 0.20),
        ("spid/minado/rotura_azul.wav", 0.46, [659.25, 830.61, 987.77, 1318.51, 1661.22], 0.18),
    ]
    for path, dur, freqs, amp in configs:
        samples = []
        for i in range(int(dur * SAMPLE_RATE)):
            t = i / SAMPLE_RATE
            # Destello de rotura inicial
            crack = rng.uniform(-1.0, 1.0) * math.exp(-75.0 * t) * 0.24
            chime = 0.0
            for idx, f in enumerate(freqs):
                t_note = t - idx * 0.032
                if t_note >= 0.0:
                    e = math.exp(-10.5 * t_note) * min(1.0, t_note * 240.0)
                    chime += (math.sin(TAU * f * t_note) + 0.28 * math.sin(TAU * f * 2.0 * t_note)) * e * amp
            samples.append(soft_clip(crack + chime, 1.25))
        save_wav(path, samples)


# ==============================================================================
# 4. HELPER DE TONOS SINTÉTICOS
# ==============================================================================

def _render_chirp_sequence(notes: list[tuple[float, float, float, float]]) -> list[float]:
    """notes = [(start_s, dur_s, f_start, f_end), ...]"""
    total = max(s + d for s, d, _, _ in notes) + 0.03
    out = [0.0] * int(total * SAMPLE_RATE)
    for start_s, dur_s, f0, f1 in notes:
        i0 = int(start_s * SAMPLE_RATE)
        n = int(dur_s * SAMPLE_RATE)
        phase = 0.0
        for j in range(n):
            idx = i0 + j
            if idx >= len(out):
                break
            lt = j / SAMPLE_RATE
            u = lt / dur_s
            f = f0 * ((f1 / f0) ** u)
            f += math.sin(TAU * 18.0 * lt) * (f * 0.012)
            phase += TAU * f / SAMPLE_RATE
            env = adsr(lt, dur_s, 0.008, 0.025, 0.72, 0.03)
            sig = (math.sin(phase) * 0.72 + math.sin(phase * 2.0) * 0.18 + math.sin(phase * 3.0) * 0.06) * env * 0.42
            out[idx] += sig
    return out


# ==============================================================================
# 5. SPID: ACCIONES Y ERRORES
# ==============================================================================

def generar_acciones_y_errores() -> None:
    rng = random.Random(303)

    # Transferencia inicio: haz magnético ascendente
    dur_ti = 0.36
    ti = []
    phase = 0.0
    for i in range(int(dur_ti * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        u = t / dur_ti
        f = 280.0 + 620.0 * (u ** 1.4)
        phase += TAU * f / SAMPLE_RATE
        env = adsr(t, dur_ti, 0.04, 0.10, 0.75, 0.10)
        pulse = 0.75 + 0.25 * math.sin(TAU * 28.0 * t)
        ti.append((math.sin(phase) * 0.55 + math.sin(phase * 1.5) * 0.22) * env * pulse * 0.45)
    save_wav("spid/acciones/transferencia_inicio.wav", ti)

    # Transferencia fin: confirmación armónica limpia
    save_wav("spid/acciones/transferencia_fin.wav", _render_chirp_sequence([
        (0.00, 0.09, 587.33, 587.33),
        (0.08, 0.20, 880.00, 880.00),
    ]))

    # Reset a base: teletransporte/retorno rápido
    dur_rst = 0.34
    rst = []
    phase = 0.0
    for i in range(int(dur_rst * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        u = t / dur_rst
        f = 740.0 * (0.45 ** u) + 120.0 * math.sin(TAU * 16.0 * t)
        phase += TAU * f / SAMPLE_RATE
        env = adsr(t, dur_rst, 0.02, 0.10, 0.60, 0.12)
        rst.append((math.sin(phase) * 0.6 + math.sin(phase * 2.0) * 0.15) * env * 0.42)
    save_wav("spid/acciones/reset_base.wav", rst)

    # Choque con borde del mapa
    dur_choque = 0.22
    choque = []
    for i in range(int(dur_choque * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        thud = math.sin(TAU * (120.0 - 65.0 * t / dur_choque) * t) * math.exp(-24.0 * t) * 0.55
        buzz = math.sin(TAU * 190.0 * t) * math.exp(-16.0 * t) * 0.22
        noise = rng.uniform(-1.0, 1.0) * math.exp(-45.0 * t) * 0.18
        choque.append(soft_clip(thud + buzz + noise, 1.5))
    save_wav("spid/errores/choque_borde.wav", choque)

    # Taladro bloqueado (rebote metálico sobre cristal duro)
    dur_bloq = 0.26
    bloq = []
    for i in range(int(dur_bloq * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        clink = (
            math.sin(TAU * 1180.0 * t) * 0.30
            + math.sin(TAU * 1790.0 * t) * 0.22
        ) * math.exp(-28.0 * t)
        rechazo = math.sin(TAU * (290.0 - 110.0 * t / dur_bloq) * t) * math.exp(-14.0 * t) * 0.35
        bloq.append(soft_clip(clink + rechazo, 1.35))
    save_wav("spid/errores/taladro_bloqueado.wav", bloq)


# ==============================================================================
# 6. UI / INTERFAZ
# ==============================================================================

def generar_ui() -> None:
    # Click táctil limpio
    dur_click = 0.085
    click = []
    for i in range(int(dur_click * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.exp(-42.0 * t) * min(1.0, t * 240.0)
        sig = math.sin(TAU * (330.0 - 65.0 * t / dur_click) * t) * 0.7 + math.sin(TAU * 660.0 * t) * 0.2
        click.append(sig * env * 0.55)
    save_wav("ui/click.wav", click)

    # Hover ultra suave
    dur_hover = 0.05
    hover = []
    for i in range(int(dur_hover * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.exp(-62.0 * t) * min(1.0, t * 260.0)
        hover.append(math.sin(TAU * 560.0 * t) * env * 0.24)
    save_wav("ui/hover.wav", hover)

    # Compra / mejora en tienda
    dur_compra = 0.42
    compra = [0.0] * int(dur_compra * SAMPLE_RATE)
    for idx, freq in enumerate([523.25, 659.25, 783.99, 1046.50]):
        start = int(idx * 0.065 * SAMPLE_RATE)
        for j in range(int(0.22 * SAMPLE_RATE)):
            pos = start + j
            if pos >= len(compra):
                break
            lt = j / SAMPLE_RATE
            e = math.exp(-12.0 * lt) * min(1.0, lt * 220.0)
            compra[pos] += (math.sin(TAU * freq * lt) + 0.2 * math.sin(TAU * freq * 2.0 * lt)) * e * 0.28
    save_wav("ui/compra_mejora.wav", compra)

    # Misión completada: fanfarria cósmica breve
    dur_mision = 0.72
    mision = [0.0] * int(dur_mision * SAMPLE_RATE)
    for start_s, freq in [(0.0, 523.25), (0.09, 659.25), (0.18, 783.99), (0.28, 1046.50)]:
        start = int(start_s * SAMPLE_RATE)
        dur_n = 0.40 if freq > 1000 else 0.26
        for j in range(int(dur_n * SAMPLE_RATE)):
            pos = start + j
            if pos >= len(mision):
                break
            lt = j / SAMPLE_RATE
            e = math.exp(-7.5 * lt) * min(1.0, lt * 180.0)
            mision[pos] += (
                math.sin(TAU * freq * lt) * 0.65
                + math.sin(TAU * freq * 2.0 * lt) * 0.16
                + math.sin(TAU * freq * 1.5 * lt) * 0.08
            ) * e * 0.30
    save_wav("ui/mision_completada.wav", mision)

    # Ejecutar código (terminal launch)
    save_wav("ui/codigo_ejecutar.wav", _render_chirp_sequence([
        (0.00, 0.06, 480.0, 720.0),
        (0.055, 0.10, 720.0, 960.0),
    ]))

    # Error de código / tienda (doble pulso suave de alerta)
    dur_err = 0.28
    err = [0.0] * int(dur_err * SAMPLE_RATE)
    for start_s, f in [(0.0, 310.0), (0.12, 240.0)]:
        start = int(start_s * SAMPLE_RATE)
        for j in range(int(0.11 * SAMPLE_RATE)):
            pos = start + j
            if pos >= len(err):
                break
            lt = j / SAMPLE_RATE
            e = adsr(lt, 0.11, 0.008, 0.03, 0.55, 0.04)
            sig = (math.sin(TAU * f * lt) * 0.65 + math.sin(TAU * f * 1.5 * lt) * 0.22) * e * 0.42
            err[pos] += sig
    save_wav("ui/error_codigo.wav", err)


def main() -> None:
    print(f"Generando librería de sonidos en: {SONIDOS_DIR}")
    generar_musica_asteroide()
    generar_musica_menu()
    generar_movimiento()
    generar_minado()
    generar_acciones_y_errores()
    generar_ui()
    print("Listo: todos los sonidos procedurales sin copyright generados correctamente.")


if __name__ == "__main__":
    main()
