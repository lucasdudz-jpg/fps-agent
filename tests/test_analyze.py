"""AC-10..AC-13 — métricas, estatística, anomalias estruturais e relatório autocontido."""
import json
import math
import os
import random
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "plugins", "fps-agent", "tools", "analyze"))
import analyze  # noqa: E402
import fpsmetrics as fm  # noqa: E402

PM_HEADER = ["Application", "ProcessID", "SwapChainAddress", "PresentRuntime", "SyncInterval", "PresentFlags", "AllowsTearing", "PresentMode",
             "CPUStartDateTime", "MsBetweenSimulationStart", "MsBetweenPresents", "MsBetweenDisplayChange", "MsInPresentAPI", "MsRenderPresentLatency",
             "MsUntilDisplayed", "MsPCLatency", "MsCPUBusy", "MsCPUWait", "MsGPULatency", "MsGPUTime", "MsGPUBusy", "MsGPUWait",
             "MsAnimationError", "AnimationTime", "MsClickToPhotonLatency", "MsAllInputToPhotonLatency", "DisplayLatency", "DisplayedTime"]


def write_run(d, frametimes, app="RainbowSix.exe", status="ok", header=PM_HEADER, extra_rows=(), duration=None, frame_types=None):
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"label": os.path.basename(d), "processo_alvo": "RainbowSix.exe", "status": status, "erro": None,
                   "inicio": "2026-11-15T20:00:00.1234567-03:00", "delay_s": 0, "duracao_s": duration if duration is not None else round(sum(frametimes) / 1000.0),
                   "limpeza": {"ok": True}}, f)
    with open(os.path.join(d, "presentmon.csv"), "w", encoding="utf-8") as f:
        f.write(",".join(header) + "\n")
        for idx, ft in enumerate(frametimes):
            row = {h: "0" for h in header}
            if frame_types:
                row["FrameType"] = frame_types[idx % len(frame_types)]
            row.update({"Application": app, "SwapChainAddress": "0xAA", "PresentMode": "Hardware: Independent Flip", "MsBetweenPresents": f"{ft}",
                        "MsGPUBusy": f"{ft * 0.9}", "DisplayLatency": "5.0", "DisplayedTime": f"{ft}", "MsPCLatency": "NA", "AllowsTearing": "1"})
            f.write(",".join(row.get(h, "0") for h in header) + "\n")
        for r in extra_rows:
            f.write(r + "\n")
    with open(os.path.join(d, "gpu.csv"), "w", encoding="utf-8") as f:
        f.write("timestamp, temperature.gpu, clocks.current.graphics [MHz], utilization.gpu [%], power.draw [W], pstate, clocks_event_reasons.active\n")
        f.write("2026/11/15 20:00:01.000, 60, 2700, 97, 180.5, P0, 0x0000000000000004\n")
        f.write("2026/11/15 20:00:02.000, 62, 2715, 98, 185.0, P0, 0x0000000000000000\n")
    with open(os.path.join(d, "cpu.csv"), "w", encoding="utf-8") as f:
        f.write('"(PDH-CSV 4.0)","\\\\PC\\Processor Information(_Total)\\% Processor Utility","\\\\PC\\Processor(0)\\% Processor Time","\\\\PC\\Processor(1)\\% Processor Time","\\\\PC\\Processor(_Total)\\% DPC Time"\n')
        f.write('"11/15/2026 20:00:01.000","30","90","10","0.5"\n"11/15/2026 20:00:02.000"," ","95","20","0.7"\n')


class TestMetrics(unittest.TestCase):
    def test_ac10_hand_example(self):
        """AC-10: exemplo calculado à mão do SPEC."""
        ft = [10.0] * 98 + [20.0, 40.0]
        m = fm.frame_metrics(ft)
        self.assertEqual(m["frames"], 100)
        self.assertAlmostEqual(m["avg_fps"], 100 / 1.04, places=4)   # 96.1538 (ponderado no tempo)
        self.assertAlmostEqual(m["median_ms"], 10.0)
        self.assertAlmostEqual(m["low1_fps"], 25.0)
        self.assertAlmostEqual(m["low01_fps"], 25.0)
        self.assertAlmostEqual(m["p99_ms"], 20.0)
        self.assertAlmostEqual(m["p1_fps"], 50.0)
        self.assertAlmostEqual(m["stutter_pct"], 1.0)
        self.assertAlmostEqual(m["sd_ms"], 9.84 ** 0.5, places=4)

    def test_ac10_avg_is_time_weighted_not_mean_of_fps(self):
        m = fm.frame_metrics([5.0, 15.0])
        self.assertAlmostEqual(m["avg_fps"], 100.0)            # 2 quadros em 20 ms
        self.assertNotAlmostEqual(m["avg_fps"], (200 + 66.6667) / 2, places=1)


class TestReviewRegressions(unittest.TestCase):
    """Regressões da revisão independente."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="fpsagent-py-")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_rev11_percentile_exact_at_multiples_of_1000(self):
        for n in (1000, 2000, 7000, 20000):
            s = sorted([1.0] * (n - 2) + [30.0, 100.0])
            self.assertEqual(fm.nearest_rank(s, 99.9), s[math.ceil(999 * n / 1000) - 1], n)
            self.assertEqual(fm.low_fps(s, 0.1), 1000.0 / (sum(s[-(n // 1000):]) / (n // 1000)), n)
        s = sorted([1.0] * 998 + [30.0, 100.0])
        self.assertEqual(fm.nearest_rank(s, 99.9), 30.0)   # antes: 100.0 (erro de ponto flutuante)

    def test_rev12_generated_frames_rejected(self):
        d = os.path.join(self.tmp, "fg")
        write_run(d, [3.0] * 3000, header=PM_HEADER + ["FrameType"], frame_types=["Application"] * 19 + ["Intel XeSS-FG"])
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)

    def test_rev12_application_frametype_accepted(self):
        d = os.path.join(self.tmp, "app")
        write_run(d, [3.0] * 3000, header=PM_HEADER + ["FrameType"], frame_types=["Application"])
        s, _ = analyze.analyze_run(d)
        self.assertEqual(s["metrics"]["frames"], 3000)

    def test_rev12_low_coverage_rejected(self):
        d = os.path.join(self.tmp, "cov")
        write_run(d, [4.0] * 2000, duration=60)   # 8 s de quadros numa captura de 60 s
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)

    def test_skip_start_discards_initial_transition(self):
        """--skip-start: um pico de 88 ms nos primeiros 2 s some das métricas; o resto fica igual."""
        d = os.path.join(self.tmp, "skip")
        ft = [2.5] * 400 + [88.0] + [2.5] * 20000     # 1 s, pico, depois 50 s estáveis
        write_run(d, ft)
        s0, _ = analyze.analyze_run(d, write=False)
        s5, ft5 = analyze.analyze_run(d, write=False, skip_s=5)
        self.assertGreater(s0["metrics"]["max_ms"] if "max_ms" in s0["metrics"] else max(ft), 80.0)
        self.assertEqual(max(ft5), 2.5)                          # pico descartado
        self.assertAlmostEqual(s5["metrics"]["low01_fps"], 400.0)
        self.assertLess(s0["metrics"]["low01_fps"], 400.0)
        self.assertEqual(s5["inicio_descartado_s"], 5.0)
        self.assertTrue(any("início descartado" in w for w in s5["avisos"]))
        self.assertGreater(s0["metrics"]["frames"], s5["metrics"]["frames"])

    def test_bench_align_finds_transition_regardless_of_click_time(self):
        """--bench: mesma janela de 45 s após o carregamento, com o clique cedo (2 s) ou tarde (12 s)."""
        body = [2.5] * 8000 + [6.0] * 200 + [2.5] * 12000        # 20 s + trecho mais pesado + 30 s
        early = [2.5] * 800 + [88.0] + body                        # transição em ~2 s
        late = [2.5] * 4800 + [40.0, 120.0] + body                 # transição em ~12 s (pico menor antes)
        for name, ft in (("early", early), ("late", late)):
            write_run(os.path.join(self.tmp, name), ft, duration=70)
        a, fa = analyze.analyze_run(os.path.join(self.tmp, "early"), write=False, bench_align=True, segment_s=45)
        b, fb = analyze.analyze_run(os.path.join(self.tmp, "late"), write=False, bench_align=True, segment_s=45)
        self.assertEqual(max(fa), 6.0); self.assertEqual(max(fb), 6.0)          # transição fora; trecho pesado dentro
        self.assertAlmostEqual(a["metrics"]["avg_fps"], b["metrics"]["avg_fps"], places=1)
        self.assertAlmostEqual(sum(fa) / 1000.0, 45.0, delta=0.1)
        self.assertGreater(b["inicio_descartado_s"], a["inicio_descartado_s"] + 9)

    def test_bench_align_without_transition_is_structural_error(self):
        d = os.path.join(self.tmp, "notrans")
        write_run(d, [2.5] * 24000, duration=60)
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d, write=False, bench_align=True, segment_s=45)

    def test_compare_min_runs_two(self):
        da = [os.path.join(self.tmp, f"a{i}") for i in range(2)]
        db = [os.path.join(self.tmp, f"b{i}") for i in range(2)]
        for i, d in enumerate(da): write_run(d, [3.0 + 0.01 * i] * 3000)
        for i, d in enumerate(db): write_run(d, [2.0 + 0.01 * i] * 3000)
        r3 = analyze.compare_runs(da, db)
        r2 = analyze.compare_runs(da, db, min_runs=2)
        fps3 = next(r for r in r3["rows"] if r["metric"] == "avg_fps")
        fps2 = next(r for r in r2["rows"] if r["metric"] == "avg_fps")
        self.assertEqual(fps3["verdict"], "dados_insuficientes")
        self.assertEqual(fps2["verdict"], "melhora")
        self.assertEqual(analyze.compare_runs(da, db, min_runs=1)["rows"][0]["verdict"], r2["rows"][0]["verdict"])   # piso 2

    def test_skip_start_zero_is_unchanged(self):
        d = os.path.join(self.tmp, "noskip")
        write_run(d, [3.0] * 3000)
        a, _ = analyze.analyze_run(d, write=False)
        b, _ = analyze.analyze_run(d, write=False, skip_s=0)
        self.assertEqual(a["metrics"], b["metrics"])

    def test_rev12_telemetry_without_timestamp_excluded(self):
        p = os.path.join(self.tmp, "gpu.csv")
        with open(p, "w", encoding="utf-8") as f:
            f.write("timestamp, temperature.gpu\n2026/11/15 20:00:01.000, 60\nlixo, 99\n")
        win = (analyze.dt.datetime(2026, 11, 15, 20, 0, 0), analyze.dt.datetime(2026, 11, 15, 20, 0, 5))
        g = analyze.load_gpu(p, win)
        self.assertEqual(g["samples"], 1)
        self.assertEqual(g["temperature.gpu"]["max"], 60.0)


class TestStats(unittest.TestCase):
    def test_ac11_t_pvalues_match_tables(self):
        self.assertAlmostEqual(fm.t_two_sided_p(2.776445, 4), 0.05, places=4)
        self.assertAlmostEqual(fm.t_two_sided_p(2.228139, 10), 0.05, places=4)
        self.assertAlmostEqual(fm.t_two_sided_p(1.959964, 1e6), 0.05, places=3)
        self.assertAlmostEqual(fm.t_two_sided_p(0.0, 7), 1.0, places=6)
        self.assertAlmostEqual(fm.t_critical(4), 2.776445, places=3)

    def test_ac11_identical_groups_inconclusive(self):
        r = fm.compare_metric([300, 302, 298, 301, 299], [300, 302, 298, 301, 299], "avg_fps")
        self.assertEqual(r["verdict"], "inconclusivo")

    def test_ac11_clear_improvement(self):
        r = fm.compare_metric([300, 301, 299, 300, 300], [320, 321, 319, 320, 321], "avg_fps")
        self.assertEqual(r["verdict"], "melhora")

    def test_ac11_lower_is_better_for_ms(self):
        r = fm.compare_metric([4.0, 4.1, 3.9, 4.0, 4.0], [5.0, 5.1, 4.9, 5.0, 5.0], "p99_ms")
        self.assertEqual(r["verdict"], "piora")

    def test_ac11_significant_but_within_noise_is_inconclusive(self):
        # muitas execuções => p pequeno, mas Δ (~1%) menor que o ruído (~3%) => inconclusivo (R-08)
        rnd = random.Random(1)
        a = [300 + rnd.gauss(0, 9) for _ in range(400)]
        b = [303 + rnd.gauss(0, 9) for _ in range(400)]
        r = fm.compare_metric(a, b, "avg_fps")
        self.assertLess(r["p"], 0.05)
        self.assertLess(abs(r["delta_pct"]), r["noise_pct"])
        self.assertEqual(r["verdict"], "inconclusivo")

    def test_ac11_insufficient_runs(self):
        self.assertEqual(fm.compare_metric([300, 301], [320, 321, 322], "avg_fps")["verdict"], "dados_insuficientes")


class TestStructural(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="fpsagent-py-")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def assertNoReport(self, d):
        self.assertFalse(os.path.exists(os.path.join(d, "report.html")))
        self.assertFalse(os.path.exists(os.path.join(d, "summary.json")))

    def test_ac12_missing_frametime_column(self):
        d = os.path.join(self.tmp, "r1")
        write_run(d, [4.0] * 2000, header=[h for h in PM_HEADER if h != "MsBetweenPresents"])
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)
        self.assertNoReport(d)

    def test_ac12_too_few_frames(self):
        d = os.path.join(self.tmp, "r2")
        write_run(d, [4.0] * 500)
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)
        self.assertNoReport(d)

    def test_ac12_target_absent(self):
        d = os.path.join(self.tmp, "r3")
        write_run(d, [4.0] * 2000, app="chrome.exe")
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)
        self.assertNoReport(d)

    def test_ac12_failed_capture_status(self):
        d = os.path.join(self.tmp, "r4")
        write_run(d, [4.0] * 2000, status="erro")
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)
        self.assertNoReport(d)

    def test_ac12_too_many_invalid_frames(self):
        d = os.path.join(self.tmp, "r5")
        bad = ["RainbowSix.exe,1,0xAA" + ",NA" * (len(PM_HEADER) - 3)] * 200
        write_run(d, [4.0] * 2000, extra_rows=bad)
        with self.assertRaises(analyze.StructuralError):
            analyze.analyze_run(d)

    def test_ac12_cli_returns_error_code(self):
        d = os.path.join(self.tmp, "r6")
        write_run(d, [4.0] * 10)
        self.assertEqual(analyze.main(["run", d]), 2)


class TestReport(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="fpsagent-py-")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_ac13_run_report_selfcontained(self):
        d = os.path.join(self.tmp, "ok")
        rnd = random.Random(2)
        write_run(d, [3.3 + rnd.random() for _ in range(3000)])
        s, _ = analyze.analyze_run(d)
        with open(os.path.join(d, "report.html"), encoding="utf-8") as fh: html = fh.read()
        self.assertNotIn("http", html.lower())
        self.assertIn("<svg", html)
        self.assertEqual(s["gpu"]["samples"], 2)
        self.assertAlmostEqual(s["gpu"]["limitadores_pct"]["power_cap"], 50.0)
        self.assertAlmostEqual(s["metrics"]["gpu_busy_ratio"], 0.9, places=6)
        self.assertEqual(s["cpu"]["thread_mais_carregada_pct"]["max"], 95.0)
        self.assertIsNone(s["metrics"]["latency_pc_ms"])   # 'NA' => não medido, não zero

    def test_ac13_compare_report_selfcontained(self):
        rnd = random.Random(3)
        a, b = [], []
        for i in range(3):
            da, db = os.path.join(self.tmp, f"a{i}"), os.path.join(self.tmp, f"b{i}")
            write_run(da, [3.33 + rnd.gauss(0, 0.05) for _ in range(3000)]); a.append(da)
            write_run(db, [3.03 + rnd.gauss(0, 0.05) for _ in range(3000)]); b.append(db)
        out = os.path.join(self.tmp, "cmp.html")
        self.assertEqual(analyze.main(["compare", "--a", *a, "--b", *b, "--out", out]), 0)
        with open(out, encoding="utf-8") as fh: html = fh.read()
        self.assertNotIn("http", html.lower())
        with open(os.path.splitext(out)[0] + ".json", encoding="utf-8") as fh: res = json.load(fh)
        avg = next(r for r in res["rows"] if r["metric"] == "avg_fps")
        self.assertEqual(avg["verdict"], "melhora")


if __name__ == "__main__":
    unittest.main()
