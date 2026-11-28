"""Métricas e estatística puras (sem I/O). Definições em docs/SPEC.md."""
import math
import statistics
from fractions import Fraction

# ------------------------------------------------------------------ quadros

def nearest_rank(sorted_vals, p):
    """Percentil por nearest-rank (p em 0..100) sobre lista já ordenada."""
    n = len(sorted_vals)
    if n == 0:
        raise ValueError("lista vazia")
    rank = max(1, math.ceil(Fraction(str(p)) * n / 100))   # exato: evita erro de ponto flutuante (revisão #11)
    return sorted_vals[rank - 1]


def low_fps(sorted_vals, pct):
    """1000 / média dos pct% maiores frametimes (mínimo 1 quadro)."""
    n = len(sorted_vals)
    k = max(1, math.ceil(Fraction(str(pct)) * n / 100))
    worst = sorted_vals[-k:]
    return 1000.0 / (sum(worst) / k)


def frame_metrics(ft):
    """ft: frametimes em ms. Retorna dicionário de métricas (SPEC: Definições de métricas)."""
    n = len(ft)
    if n == 0:
        raise ValueError("sem quadros")
    total = sum(ft)
    s = sorted(ft)
    med = statistics.median(ft)
    p99 = nearest_rank(s, 99)
    p999 = nearest_rank(s, 99.9)
    return {
        "frames": n,
        "duration_s": total / 1000.0,
        "avg_fps": 1000.0 * n / total,
        "median_fps": 1000.0 / med,
        "low1_fps": low_fps(s, 1),
        "low01_fps": low_fps(s, 0.1),
        "p99_ms": p99,
        "p999_ms": p999,
        "p1_fps": 1000.0 / p99,
        "median_ms": med,
        "mean_ms": total / n,
        "sd_ms": statistics.pstdev(ft),
        "max_ms": s[-1],
        "stutter_pct": 100.0 * sum(1 for x in ft if x > 2 * med) / n,
    }


def summarize(values):
    """média, p95, máx de uma série (ignora None)."""
    v = [x for x in values if x is not None]
    if not v:
        return None
    s = sorted(v)
    return {"n": len(v), "mean": sum(v) / len(v), "p95": nearest_rank(s, 95), "max": s[-1], "min": s[0]}

# ------------------------------------------------------------------ t de Student

def _betacf(a, b, x, itmax=300, eps=3e-14):
    qab, qap, qam = a + b, a + 1.0, a - 1.0
    c, d = 1.0, 1.0 - qab * x / qap
    d = 1.0 / (d if abs(d) > 1e-300 else 1e-300)
    h = d
    for m in range(1, itmax + 1):
        m2 = 2 * m
        aa = m * (b - m) * x / ((qam + m2) * (a + m2))
        d = 1.0 + aa * d; d = 1.0 / (d if abs(d) > 1e-300 else 1e-300)
        c = 1.0 + aa / c if abs(c) > 1e-300 else 1e300
        h *= d * c
        aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2))
        d = 1.0 + aa * d; d = 1.0 / (d if abs(d) > 1e-300 else 1e-300)
        c = 1.0 + aa / c if abs(c) > 1e-300 else 1e300
        de = d * c
        h *= de
        if abs(de - 1.0) < eps:
            break
    return h


def betainc(a, b, x):
    """Beta incompleta regularizada I_x(a, b)."""
    if x <= 0:
        return 0.0
    if x >= 1:
        return 1.0
    lbt = math.lgamma(a + b) - math.lgamma(a) - math.lgamma(b) + a * math.log(x) + b * math.log(1 - x)
    bt = math.exp(lbt)
    if x < (a + 1) / (a + b + 2):
        return bt * _betacf(a, b, x) / a
    return 1.0 - bt * _betacf(b, a, 1 - x) / b


def t_two_sided_p(t, df):
    if df <= 0:
        return float("nan")
    return betainc(df / 2.0, 0.5, df / (df + t * t))


def t_critical(df, alpha=0.05):
    """t tal que p bicaudal = alpha (bisseção)."""
    lo, hi = 0.0, 1000.0
    for _ in range(200):
        mid = (lo + hi) / 2
        if t_two_sided_p(mid, df) > alpha:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def group_stats(values):
    n = len(values)
    m = sum(values) / n
    sd = statistics.stdev(values) if n > 1 else 0.0
    ci = t_critical(n - 1) * sd / math.sqrt(n) if n > 1 else float("nan")
    return {"n": n, "mean": m, "sd": sd, "cv_pct": (100.0 * sd / m) if m else float("nan"), "ci95": ci}


def welch(a, b):
    """Teste t de Welch. Retorna (t, df, p)."""
    na, nb = len(a), len(b)
    ma, mb = sum(a) / na, sum(b) / nb
    va, vb = statistics.variance(a), statistics.variance(b)
    se2 = va / na + vb / nb
    if se2 == 0:
        return (0.0, float(na + nb - 2), 1.0 if ma == mb else 0.0)
    t = (mb - ma) / math.sqrt(se2)
    df = se2 ** 2 / ((va / na) ** 2 / (na - 1) + (vb / nb) ** 2 / (nb - 1)) if va > 0 and vb > 0 else float(min(na, nb) - 1)
    return (t, df, t_two_sided_p(t, df))


HIGHER_IS_BETTER = {"avg_fps": True, "median_fps": True, "low1_fps": True, "low01_fps": True, "p1_fps": True,
                    "p99_ms": False, "p999_ms": False, "sd_ms": False, "stutter_pct": False,
                    "latency_display_ms": False, "latency_pc_ms": False}


def compare_metric(a, b, metric, min_runs=3, alpha=0.05):
    """R-08: real só se p < alpha E |Δ%| > ruído (CV do baseline A). Caso contrário, inconclusivo."""
    if len(a) < min_runs or len(b) < min_runs:
        return {"metric": metric, "verdict": "dados_insuficientes", "detail": f"mínimo {min_runs} execuções por grupo (A={len(a)}, B={len(b)})"}
    ga, gb = group_stats(a), group_stats(b)
    delta_pct = 100.0 * (gb["mean"] - ga["mean"]) / ga["mean"] if ga["mean"] else float("nan")
    t, df, p = welch(a, b)
    noise = ga["cv_pct"]
    real = (p < alpha) and (abs(delta_pct) > noise)
    better = HIGHER_IS_BETTER.get(metric, True)
    if not real:
        verdict = "inconclusivo"
    else:
        verdict = "melhora" if ((delta_pct > 0) == better) else "piora"
    return {"metric": metric, "verdict": verdict, "a": ga, "b": gb, "delta_pct": delta_pct, "p": p, "t": t, "df": df, "noise_pct": noise}
