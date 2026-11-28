"""FPS Agent — análise de capturas (stdlib apenas).

  python tools/analyze/analyze.py run  <pasta_da_captura>
  python tools/analyze/analyze.py compare --a <runs A...> --b <runs B...> [--name-a X --name-b Y] --out <relatorio.html>
"""
import argparse
import csv
import datetime as dt
import html
import json
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fpsmetrics as fm  # noqa: E402

MIN_FRAMES = 1000
MAX_INVALID_SHARE = 0.05


class StructuralError(Exception):
    """Anomalia estrutural (R-09): nenhum relatório é gerado."""


ALIASES = {
    "app": ["Application"],
    "swapchain": ["SwapChainAddress"],
    "frametime": ["MsBetweenPresents", "FrameTime", "msBetweenPresents"],
    "gpu_busy": ["MsGPUBusy", "GPUBusy", "msGPUActive"],
    "cpu_busy": ["MsCPUBusy", "CPUBusy"],
    "display_latency": ["MsDisplayLatency", "DisplayLatency"],
    "pc_latency": ["MsPCLatency", "PCLatency"],
    "click_latency": ["MsClickToPhotonLatency", "ClickToPhotonLatency"],
    "displayed": ["DisplayedTime", "MsDisplayedTime", "msBetweenDisplayChange"],
    "present_mode": ["PresentMode"],
    "allows_tearing": ["AllowsTearing"],
    "frame_type": ["FrameType"],
}
MIN_COVERAGE = 0.80          # soma dos frametimes / duração pedida
BENCH_TRANSITION_MS = 50.0   # quadro de carregamento que marca o início do benchmark do jogo (medido: 64–168 ms)
BENCH_SEARCH_S = 30.0        # procura o início só nos primeiros N s da captura
BENCH_SETTLE_S = 1.0         # margem após a transição
BENCH_SEGMENT_S = 45.0       # trecho fixo analisado após o início do benchmark
MAX_GENERATED_SHARE = 0.01   # quadros gerados (frame generation) acima disso => métricas não comparáveis


def _col(header, key):
    for name in ALIASES[key]:
        if name in header:
            return name
    return None


def _num(v):
    try:
        x = float(v)
        return x if math.isfinite(x) else None
    except (TypeError, ValueError):
        return None

# ------------------------------------------------------------------ PresentMon

def load_presentmon(path, target, skip_s=0.0, bench_align=False, segment_s=0.0):
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        raise StructuralError(f"CSV do PresentMon ausente ou vazio: {path}")
    with open(path, newline="", encoding="utf-8-sig", errors="replace") as f:
        rd = csv.DictReader(f)
        header = rd.fieldnames or []
        cols = {k: _col(header, k) for k in ALIASES}
        if not cols["app"] or not cols["frametime"]:
            raise StructuralError(f"colunas obrigatórias ausentes (Application/frametime). Cabeçalho: {header[:12]}")
        rows = [r for r in rd if (r.get(cols["app"]) or "").lower() == target.lower()]
    if not rows:
        raise StructuralError(f"processo-alvo '{target}' não aparece na captura")
    # swapchain dominante
    chains = {}
    for r in rows:
        chains[r.get(cols["swapchain"]) if cols["swapchain"] else "?"] = chains.get(r.get(cols["swapchain"]) if cols["swapchain"] else "?", 0) + 1
    main_chain, main_n = max(chains.items(), key=lambda kv: kv[1])
    warnings = []
    if len(chains) > 1:
        warnings.append(f"{len(chains)} swapchains; usando a dominante ({100.0 * main_n / len(rows):.1f}% dos quadros)")
    if cols["swapchain"]:
        rows = [r for r in rows if r.get(cols["swapchain"]) == main_chain]
    if cols["frame_type"]:
        gen = sum(1 for r in rows if (r.get(cols["frame_type"]) or "Application") not in ("Application", "NotSet", "", "NA"))
        if gen / len(rows) > MAX_GENERATED_SHARE:
            raise StructuralError(f"{gen}/{len(rows)} quadros gerados (frame generation) — FPS/lows não comparáveis com renderização real")
        rows = [r for r in rows if (r.get(cols["frame_type"]) or "Application") in ("Application", "NotSet", "", "NA")]
    ft, invalid = [], 0
    series = {k: [] for k in ("gpu_busy", "cpu_busy", "display_latency", "pc_latency", "click_latency")}
    dropped, modes, tearing = 0, {}, 0
    # skip_s: descarta o início da captura (ex.: transição de carregamento do benchmark do jogo).
    # bench_align: acha o início real do benchmark do jogo (último quadro >= BENCH_TRANSITION_MS nos primeiros
    # BENCH_SEARCH_S s) e começa BENCH_SETTLE_S depois dele — independe de quando o usuário clicou.
    # segment_s: usa só esse trecho após o início (mesmo pedaço do benchmark em todas as execuções).
    # Tempo decorrido = soma dos frametimes, sem depender do formato de data do CSV.
    skip_ms = max(0.0, float(skip_s or 0)) * 1000.0
    if bench_align:
        el, mark = 0.0, None
        for r in rows:
            x = _num(r.get(cols["frametime"]))
            if x is None or x <= 0:
                continue
            if el > BENCH_SEARCH_S * 1000.0:
                break
            el += x
            if x >= BENCH_TRANSITION_MS:
                mark = el
        if mark is None:
            raise StructuralError(f"início do benchmark não encontrado (nenhum quadro >= {BENCH_TRANSITION_MS:g} ms nos primeiros {BENCH_SEARCH_S:g} s)")
        skip_ms = max(skip_ms, mark + BENCH_SETTLE_S * 1000.0)
    end_ms = skip_ms + float(segment_s) * 1000.0 if segment_s else None
    elapsed_ms, skipped = 0.0, 0
    for r in rows:
        x = _num(r.get(cols["frametime"]))
        if x is None or x <= 0:
            if elapsed_ms >= skip_ms and (end_ms is None or elapsed_ms < end_ms):
                invalid += 1
            continue
        if elapsed_ms < skip_ms:
            elapsed_ms += x
            skipped += 1
            continue
        if end_ms is not None and elapsed_ms >= end_ms:
            break
        elapsed_ms += x
        ft.append(x)
        for k in series:
            series[k].append(_num(r.get(cols[k])) if cols[k] else None)
        if cols["displayed"] and _num(r.get(cols["displayed"])) is None:
            dropped += 1
        if cols["present_mode"]:
            m = r.get(cols["present_mode"]) or "?"
            modes[m] = modes.get(m, 0) + 1
        if cols["allows_tearing"] and r.get(cols["allows_tearing"]) == "1":
            tearing += 1
    total = len(ft) + invalid
    if total and invalid / total > MAX_INVALID_SHARE:
        raise StructuralError(f"{invalid}/{total} quadros com frametime inválido (> {MAX_INVALID_SHARE:.0%})")
    if len(ft) < MIN_FRAMES:
        raise StructuralError(f"apenas {len(ft)} quadros válidos (mínimo {MIN_FRAMES})")
    if skipped:
        warnings.append(f"início descartado: {skip_ms / 1000.0:.1f} s ({skipped} quadros)" + (" — alinhado ao início do benchmark" if bench_align else ""))
    if end_ms is not None and elapsed_ms < end_ms - 1000.0:
        raise StructuralError(f"trecho curto: {elapsed_ms / 1000.0 - skip_ms / 1000.0:.1f} s após o início (pedido {segment_s:g} s)")
    return {"frametimes": ft, "series": series, "dropped": dropped, "modes": modes, "tearing": tearing,
            "columns": {k: v for k, v in cols.items() if v}, "warnings": warnings, "skipped_s": skip_ms / 1000.0,
            "segment_s": float(segment_s) if segment_s else None}

# ------------------------------------------------------------------ telemetria

def _parse_local(ts):
    ts = re.sub(r"([+-]\d\d:\d\d|Z)$", "", ts.strip())
    ts = re.sub(r"(\.\d{6})\d+", r"\1", ts)
    for fmt in ("%Y-%m-%dT%H:%M:%S.%f", "%Y-%m-%dT%H:%M:%S", "%Y/%m/%d %H:%M:%S.%f", "%m/%d/%Y %H:%M:%S.%f"):
        try:
            return dt.datetime.strptime(ts, fmt)
        except ValueError:
            pass
    return None


def _window(manifest):
    t0 = _parse_local(manifest.get("inicio", "")) if manifest else None
    if not t0:
        return None
    start = t0 + dt.timedelta(seconds=manifest.get("delay_s", 0))
    return start, start + dt.timedelta(seconds=manifest.get("duracao_s", 0))


def load_gpu(path, win):
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        return None
    with open(path, newline="", encoding="utf-8-sig", errors="replace") as f:
        rows = list(csv.reader(f, skipinitialspace=True))
    if len(rows) < 2:
        return None
    hdr = [h.strip() for h in rows[0]]
    data = []
    for r in rows[1:]:
        if len(r) != len(hdr):
            continue
        t = _parse_local(r[0])
        if win and (t is None or not (win[0] <= t <= win[1])):   # sem horário válido => fora (revisão #12)
            continue
        data.append(dict(zip(hdr, r)))
    if not data:
        return None
    out = {"samples": len(data)}
    for h in hdr:
        if h in ("timestamp", "pstate", "clocks_event_reasons.active"):
            continue
        s = fm.summarize([_num(d[h]) for d in data])
        if s:
            out[h] = s
    flags = {"power_cap": 0x4, "hw_slowdown": 0x8, "sw_thermal": 0x20, "hw_thermal": 0x40, "power_brake": 0x80}
    reasons = [int(d.get("clocks_event_reasons.active", "0"), 16) if (d.get("clocks_event_reasons.active") or "").startswith("0x") else 0 for d in data]
    out["limitadores_pct"] = {k: 100.0 * sum(1 for r in reasons if r & bit) / len(reasons) for k, bit in flags.items()}
    return out


def load_cpu(path, win):
    """cpu.csv em dois formatos: o novo (coletor WMI, colunas fixas, independe do idioma do Windows) e o antigo (typeperf)."""
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        return None
    with open(path, newline="", encoding="utf-8-sig", errors="replace") as f:
        rows = list(csv.reader(f))
    if len(rows) < 2:
        return None
    hdr = [h.strip() for h in rows[0]]
    if "util_total_pct" in hdr:   # formato WMI
        ix = {h: i for i, h in enumerate(hdr)}
        i_util, i_perf, i_dpc, i_int, i_max = ix.get("util_total_pct"), ix.get("perf_vs_base_pct"), ix.get("dpc_pct"), ix.get("interrupt_pct"), ix.get("max_core_pct")
        idx_core = []
    else:                          # formato typeperf (legado)
        idx_core = [i for i, h in enumerate(hdr) if re.search(r"\\Processor\(\d+\)\\% Processor Time$", h)]
        def find(rx):
            return next((i for i, h in enumerate(hdr) if re.search(rx, h)), None)
        i_util, i_perf = find(r"Processor Information\(_Total\)\\% Processor Utility$"), find(r"Processor Information\(_Total\)\\% Processor Performance$")
        i_dpc, i_int, i_max = find(r"\\% DPC Time$"), find(r"\\% Interrupt Time$"), None
    util, perf, maxcore, dpc, intr = [], [], [], [], []
    for r in rows[1:]:
        if len(r) != len(hdr):
            continue
        t = _parse_local(r[0])
        if win and (t is None or not (win[0] <= t <= win[1])):   # sem horário válido => fora (revisão #12)
            continue
        g = lambda i: _num(r[i]) if i is not None else None  # noqa: E731
        util.append(g(i_util)); perf.append(g(i_perf)); dpc.append(g(i_dpc)); intr.append(g(i_int))
        if i_max is not None:
            maxcore.append(g(i_max))
        else:
            cores = [c for c in (_num(r[i]) for i in idx_core) if c is not None]
            maxcore.append(max(cores) if cores else None)
    if not util:
        return None
    return {"samples": len(util), "utilidade_total_pct": fm.summarize(util), "desempenho_vs_base_pct": fm.summarize(perf),
            "thread_mais_carregada_pct": fm.summarize(maxcore), "dpc_pct": fm.summarize(dpc), "interrupcoes_pct": fm.summarize(intr)}

# ------------------------------------------------------------------ análise de uma captura

def analyze_run(run_dir, write=True, skip_s=0.0, bench_align=False, segment_s=0.0):
    mpath = os.path.join(run_dir, "manifest.json")
    if not os.path.exists(mpath):
        raise StructuralError(f"manifest.json ausente em {run_dir}")
    with open(mpath, encoding="utf-8-sig") as f:
        manifest = json.load(f)
    if manifest.get("status") != "ok":
        raise StructuralError(f"captura com status '{manifest.get('status')}': {manifest.get('erro')}")
    pm = load_presentmon(os.path.join(run_dir, "presentmon.csv"), manifest["processo_alvo"], skip_s, bench_align, segment_s)
    m = fm.frame_metrics(pm["frametimes"])
    want = pm["segment_s"] or max(0.0, float(manifest.get("duracao_s") or 0) - pm["skipped_s"])
    if want > 0 and m["duration_s"] < MIN_COVERAGE * want:
        raise StructuralError(f"captura cobre {m['duration_s']:.1f} s de {want:.0f} s pedidos (< {MIN_COVERAGE:.0%}) — jogo minimizado/pausado?")
    s = pm["series"]
    gb = [x for x in s["gpu_busy"] if x is not None]
    m["gpu_busy_ratio"] = (sum(gb) / sum(f for f, g in zip(pm["frametimes"], s["gpu_busy"]) if g is not None)) if gb else None
    lat_d, lat_pc = fm.summarize(s["display_latency"]), fm.summarize(s["pc_latency"])
    m["latency_display_ms"] = lat_d["mean"] if lat_d else None
    m["latency_pc_ms"] = lat_pc["mean"] if lat_pc else None
    m["dropped_pct"] = 100.0 * pm["dropped"] / m["frames"]
    gbr = m["gpu_busy_ratio"]
    hint = None
    if gbr is not None:
        hint = "provável limite de GPU" if gbr >= 0.95 else ("provável limite de CPU/engine" if gbr <= 0.80 else "misto/indefinido")
    win = _window(manifest)
    if win and pm["skipped_s"]:
        start = win[0] + dt.timedelta(seconds=pm["skipped_s"])
        end = min(win[1], start + dt.timedelta(seconds=pm["segment_s"])) if pm["segment_s"] else win[1]
        win = (start, end)
    summary = {
        "label": manifest.get("label"), "run_dir": os.path.abspath(run_dir), "inicio": manifest.get("inicio"), "notas": manifest.get("notas"),
        "inicio_descartado_s": pm["skipped_s"], "trecho_s": pm["segment_s"], "alinhado_benchmark": bool(bench_align),
        "metrics": m, "gargalo_heuristica": hint,
        "latencias": {"display": lat_d, "pc_latency": lat_pc, "click_to_photon": fm.summarize(s["click_latency"]),
                      "nota": "Medidas por software (PresentMon). Latência total clique→fóton real exige hardware dedicado."},
        "present_modes": pm["modes"], "tearing_pct": 100.0 * pm["tearing"] / m["frames"],
        "gpu": load_gpu(os.path.join(run_dir, "gpu.csv"), win), "cpu": load_cpu(os.path.join(run_dir, "cpu.csv"), win),
        "colunas_usadas": pm["columns"], "avisos": pm["warnings"], "limpeza_ok": (manifest.get("limpeza") or {}).get("ok"),
    }
    if write:
        with open(os.path.join(run_dir, "summary.json"), "w", encoding="utf-8") as f:
            json.dump(summary, f, ensure_ascii=False, indent=2)
        with open(os.path.join(run_dir, "report.html"), "w", encoding="utf-8") as f:
            f.write(render_run_html(summary, pm["frametimes"]))
    return summary, pm["frametimes"]

# ------------------------------------------------------------------ HTML (autocontido, sem recursos externos)

CSS = """
:root{--bg:#fafaf9;--fg:#1c1917;--muted:#57534e;--card:#fff;--line:#e7e5e4;--acc:#2563eb;--good:#15803d;--bad:#b91c1c;--warn:#a16207}
@media (prefers-color-scheme:dark){:root{--bg:#0c0a09;--fg:#e7e5e4;--muted:#a8a29e;--card:#1c1917;--line:#292524;--acc:#60a5fa;--good:#4ade80;--bad:#f87171;--warn:#facc15}}
body{background:var(--bg);color:var(--fg);font:14px/1.5 system-ui,Segoe UI,sans-serif;margin:0;padding:16px;max-width:1100px;margin-inline:auto}
h1{font-size:20px;margin:8px 0}h2{font-size:16px;margin:24px 0 8px}.muted{color:var(--muted)}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:8px}
.card{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:10px}.card b{display:block;font-size:20px}
table{border-collapse:collapse;width:100%;background:var(--card)}td,th{border:1px solid var(--line);padding:6px 8px;text-align:right}th:first-child,td:first-child{text-align:left}
.melhora{color:var(--good);font-weight:600}.piora{color:var(--bad);font-weight:600}.inconclusivo,.dados_insuficientes{color:var(--warn)}
svg{width:100%;height:auto;background:var(--card);border:1px solid var(--line);border-radius:8px}.wrap{overflow-x:auto}
"""


def _f(x, d=1):
    return "—" if x is None or (isinstance(x, float) and not math.isfinite(x)) else f"{x:.{d}f}"


def svg_frametimes(ft, width=1000, height=260):
    n = len(ft)
    step = max(1, n // 1500)
    pts = []
    # downsample preservando picos: máximo de cada bloco
    for i in range(0, n, step):
        pts.append(max(ft[i:i + step]))
    s = sorted(ft)
    top = max(fm.nearest_rank(s, 99.9) * 1.3, 1.0)
    def y(v):
        return height - 20 - min(v, top) / top * (height - 40)
    xs = [40 + i * (width - 50) / max(1, len(pts) - 1) for i in range(len(pts))]
    path = " ".join(f"{'M' if i == 0 else 'L'}{xs[i]:.1f},{y(v):.1f}" for i, v in enumerate(pts))
    med = fm.nearest_rank(s, 50)
    grid = "".join(f'<line x1="40" x2="{width-10}" y1="{y(v):.1f}" y2="{y(v):.1f}" stroke="currentColor" stroke-opacity=".15"/>'
                   f'<text x="4" y="{y(v)+4:.1f}" font-size="11" fill="currentColor" fill-opacity=".7">{v:.1f}</text>'
                   for v in (top * k / 4 for k in range(5)))
    return (f'<svg viewBox="0 0 {width} {height}" role="img" aria-label="Frametime ao longo da captura">{grid}'
            f'<line x1="40" x2="{width-10}" y1="{y(med):.1f}" y2="{y(med):.1f}" stroke="var(--good)" stroke-dasharray="4 4"/>'
            f'<path d="{path}" fill="none" stroke="var(--acc)" stroke-width="1"/>'
            f'<text x="{width-12}" y="14" text-anchor="end" font-size="11" fill="currentColor">ms por quadro (pico por bloco de {step}); tracejado = mediana {med:.2f} ms</text></svg>')


def render_run_html(summary, ft):
    m = summary["metrics"]
    cards = [("FPS médio", _f(m["avg_fps"])), ("1% low", _f(m["low1_fps"])), ("0,1% low", _f(m["low01_fps"])), ("P99 frametime", _f(m["p99_ms"], 2) + " ms"),
             ("Stutter (>2× mediana)", _f(m["stutter_pct"], 2) + "%"), ("GPU busy", _f((m["gpu_busy_ratio"] or float('nan')) * 100) + "%"),
             ("Latência display (PresentMon)", _f(m["latency_display_ms"], 2) + " ms"), ("Quadros", str(m["frames"]))]
    gpu, cpu = summary.get("gpu") or {}, summary.get("cpu") or {}
    def g(k, stat="mean"):
        return _f((gpu.get(k) or {}).get(stat))
    tele = (f"<tr><td>GPU temperatura (°C)</td><td>{g('temperature.gpu')}</td><td>{g('temperature.gpu','max')}</td></tr>"
            f"<tr><td>GPU clock (MHz)</td><td>{g('clocks.current.graphics [MHz]')}</td><td>{g('clocks.current.graphics [MHz]','max')}</td></tr>"
            f"<tr><td>GPU utilização (%)</td><td>{g('utilization.gpu [%]')}</td><td>{g('utilization.gpu [%]','max')}</td></tr>"
            f"<tr><td>GPU potência (W)</td><td>{g('power.draw [W]')}</td><td>{g('power.draw [W]','max')}</td></tr>"
            f"<tr><td>CPU thread mais carregada (%)</td><td>{_f((cpu.get('thread_mais_carregada_pct') or {}).get('mean'))}</td><td>{_f((cpu.get('thread_mais_carregada_pct') or {}).get('max'))}</td></tr>"
            f"<tr><td>CPU desempenho vs clock base (%)</td><td>{_f((cpu.get('desempenho_vs_base_pct') or {}).get('mean'))}</td><td>{_f((cpu.get('desempenho_vs_base_pct') or {}).get('max'))}</td></tr>"
            f"<tr><td>DPC (%)</td><td>{_f((cpu.get('dpc_pct') or {}).get('mean'), 2)}</td><td>{_f((cpu.get('dpc_pct') or {}).get('max'), 2)}</td></tr>")
    lim = ", ".join(f"{k}: {v:.0f}%" for k, v in ((gpu.get("limitadores_pct") or {}).items()) if v > 0) or "nenhum registrado"
    modes = ", ".join(f"{html.escape(k)} ({v})" for k, v in summary["present_modes"].items()) or "—"
    warn = "".join(f"<li>{html.escape(w)}</li>" for w in summary["avisos"]) or "<li>nenhum</li>"
    return (f"<!doctype html><html lang='pt-BR'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"
            f"<title>Captura {html.escape(str(summary['label']))}</title><style>{CSS}</style></head><body>"
            f"<h1>Captura: {html.escape(str(summary['label']))}</h1><p class='muted'>{html.escape(str(summary['inicio']))} · {html.escape(str(summary.get('notas') or ''))}</p>"
            f"<div class='cards'>" + "".join(f"<div class='card'><span class='muted'>{k}</span><b>{v}</b></div>" for k, v in cards) + "</div>"
            f"<h2>Frametime</h2>{svg_frametimes(ft)}"
            f"<h2>Diagnóstico</h2><p>Gargalo (heurística, não prova): <b>{html.escape(str(summary['gargalo_heuristica']))}</b>. Modos de apresentação: {modes}. "
            f"Limitadores de clock da GPU: {lim}. Quadros descartados: {_f(m['dropped_pct'], 2)}%.</p>"
            f"<h2>Telemetria</h2><div class='wrap'><table><tr><th>Sensor</th><th>Média</th><th>Máx</th></tr>{tele}</table></div>"
            f"<h2>Avisos</h2><ul>{warn}</ul><p class='muted'>{html.escape(summary['latencias']['nota'])}</p></body></html>")


COMPARE_METRICS = [("avg_fps", "FPS médio", 1), ("low1_fps", "1% low", 1), ("low01_fps", "0,1% low", 1), ("p99_ms", "P99 frametime (ms)", 2),
                   ("stutter_pct", "Stutter %", 2), ("sd_ms", "Desvio frametime (ms)", 3), ("latency_display_ms", "Latência display (ms)", 2),
                   ("latency_pc_ms", "PC Latency (ms)", 2)]


def compare_runs(dirs_a, dirs_b, name_a="A", name_b="B", skip_s=0.0, bench_align=False, segment_s=0.0, min_runs=3):
    min_runs = max(2, int(min_runs))   # Welch precisa de variância: nunca menos de 2 por grupo
    kw = dict(skip_s=skip_s, bench_align=bench_align, segment_s=segment_s)
    sa = [analyze_run(d, **kw)[0] for d in dirs_a]
    sb = [analyze_run(d, **kw)[0] for d in dirs_b]
    rows = []
    for key, label, dec in COMPARE_METRICS:
        a = [s["metrics"][key] for s in sa if s["metrics"].get(key) is not None]
        b = [s["metrics"][key] for s in sb if s["metrics"].get(key) is not None]
        if not a or not b:
            rows.append({"metric": key, "label": label, "verdict": "sem_dados"})
            continue
        r = fm.compare_metric(a, b, key, min_runs=min_runs)
        r["label"], r["dec"] = label, dec
        rows.append(r)
    return {"name_a": name_a, "name_b": name_b, "runs_a": [s["run_dir"] for s in sa], "runs_b": [s["run_dir"] for s in sb], "rows": rows,
            "regra": "Real só com p < 0,05 (Welch) E |Δ| > ruído do baseline (CV de A). Senão: inconclusivo."}


def render_compare_html(c):
    def cell(r, g):
        if g not in r:
            return "<td>—</td>"
        return f"<td>{_f(r[g]['mean'], r['dec'])} ± {_f(r[g]['ci95'], r['dec'])}</td>"
    body = ""
    for r in c["rows"]:
        if r["verdict"] in ("sem_dados", "dados_insuficientes"):
            body += f"<tr><td>{r['label'] if 'label' in r else r['metric']}</td><td colspan=4>—</td><td class='{r['verdict']}'>{r['verdict'].replace('_', ' ')}</td></tr>"
            continue
        body += (f"<tr><td>{r['label']}</td>{cell(r, 'a')}{cell(r, 'b')}<td>{_f(r['delta_pct'], 2)}%</td><td>{_f(r['noise_pct'], 2)}% · p={r['p']:.3f}</td>"
                 f"<td class='{r['verdict']}'>{r['verdict']}</td></tr>")
    return (f"<!doctype html><html lang='pt-BR'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"
            f"<title>Comparação {html.escape(c['name_a'])} vs {html.escape(c['name_b'])}</title><style>{CSS}</style></head><body>"
            f"<h1>{html.escape(c['name_a'])} (A, n={len(c['runs_a'])}) vs {html.escape(c['name_b'])} (B, n={len(c['runs_b'])})</h1>"
            f"<p class='muted'>{html.escape(c['regra'])} Valores: média ± IC95%.</p>"
            f"<div class='wrap'><table><tr><th>Métrica</th><th>A</th><th>B</th><th>Δ (B−A)</th><th>Ruído A · p</th><th>Veredito</th></tr>{body}</table></div>"
            f"</body></html>")

# ------------------------------------------------------------------ CLI

def main(argv=None):
    ap = argparse.ArgumentParser(description="FPS Agent — análise")
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run"); r.add_argument("dir")
    c = sub.add_parser("compare"); c.add_argument("--a", nargs="+", required=True); c.add_argument("--b", nargs="+", required=True)
    c.add_argument("--name-a", default="A"); c.add_argument("--name-b", default="B"); c.add_argument("--out", required=True)
    c.add_argument("--min-runs", type=int, default=3, help="mínimo de execuções por grupo (≥ 2; padrão 3)")
    for p in (r, c):
        p.add_argument("--skip-start", type=float, default=0.0, metavar="SEG",
                       help="descarta os primeiros SEG segundos de quadros (ex.: transição do benchmark do jogo)")
        p.add_argument("--bench", action="store_true",
                       help="benchmark do jogo: alinha no início real do benchmark e usa um trecho fixo (--segment)")
        p.add_argument("--segment", type=float, default=None, metavar="SEG",
                       help="duração do trecho analisado após o início (padrão com --bench: 45 s)")
    args = ap.parse_args(argv)
    seg = args.segment if args.segment is not None else (BENCH_SEGMENT_S if args.bench else 0.0)
    try:
        if args.cmd == "run":
            s, _ = analyze_run(args.dir, skip_s=args.skip_start, bench_align=args.bench, segment_s=seg)
            m = s["metrics"]
            print(f"{s['label']}: {m['avg_fps']:.1f} fps médio | 1% low {m['low1_fps']:.1f} | 0,1% low {m['low01_fps']:.1f} | "
                  f"P99 {m['p99_ms']:.2f} ms | stutter {m['stutter_pct']:.2f}% | GPU busy {_f((m['gpu_busy_ratio'] or float('nan')) * 100)}% | {s['gargalo_heuristica']}")
            for w in s["avisos"]:
                print("AVISO:", w)
            print("Relatório:", os.path.join(args.dir, "report.html"))
        else:
            res = compare_runs(args.a, args.b, args.name_a, args.name_b, skip_s=args.skip_start, bench_align=args.bench, segment_s=seg,
                               min_runs=args.min_runs)
            with open(args.out, "w", encoding="utf-8") as f:
                f.write(render_compare_html(res))
            with open(os.path.splitext(args.out)[0] + ".json", "w", encoding="utf-8") as f:
                json.dump(res, f, ensure_ascii=False, indent=2)
            for row in res["rows"]:
                if "delta_pct" in row:
                    print(f"{row['label']}: Δ {_f(row['delta_pct'], 2)}% (ruído {_f(row['noise_pct'], 2)}%, p={row['p']:.3f}) → {row['verdict']}")
                else:
                    print(f"{row.get('label', row['metric'])}: {row['verdict']}")
            print("Relatório:", args.out)
    except StructuralError as e:
        print("ERRO ESTRUTURAL (nenhum relatório gerado):", e, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
