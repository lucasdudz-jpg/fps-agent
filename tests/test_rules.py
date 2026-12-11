"""Testes do motor de regras (AC-20..AC-24) com 'PCs simulados': o inventário real do PC de referência é copiado e
alterado para representar outros hardwares e erros comuns. Cada cenário afirma quais achados DEVEM e NÃO DEVEM aparecer."""
import copy
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "plugins", "fps-agent", "tools", "analyze"))
import rules  # noqa: E402

with open(os.path.join(HERE, "fixtures", "referencia-7800x3d-4070.json"), encoding="utf-8-sig") as f:
    BASE = json.load(f)


def pc(**mut):
    inv = copy.deepcopy(BASE)
    for path, val in mut.items():
        cur = inv
        keys = path.split("__")
        for k in keys[:-1]:
            cur = cur[int(k)] if isinstance(cur, list) else cur[k]
        last = keys[-1]
        if isinstance(cur, list):
            cur[int(last)] = val
        else:
            cur[last] = val
    return inv


def ids(res, sev=None):
    return {f["id"] for f in res["achados"] if sev is None or f["severidade"] in (sev if isinstance(sev, tuple) else (sev,))}


PROBLEMS = ("alta", "media", "baixa")
NV = {"status": "nao_verificado", "motivo": "teste"}


class RealPc(unittest.TestCase):
    def test_ac20_reference_pc_has_no_high_findings(self):
        """AC-20: PC de referência (já otimizado) não gera achado de severidade alta nem erro de regra."""
        r = rules.evaluate(BASE)
        self.assertEqual(r["erros_regras"], [])
        self.assertEqual(ids(r, "alta"), set())
        self.assertIn("SEG-01", ids(r, "ok"))
        self.assertIn("MON-02", ids(r, "ok"))
        self.assertIn("RAM-01", ids(r, "ok"))


class SimulatedPcs(unittest.TestCase):
    """AC-21: cada problema comum é detectado, com quem faz/evidência corretos, e sem falso positivo nos demais."""

    def test_monitor_on_motherboard(self):
        inv = pc(gpus__0__ligada_a_monitor=False, gpus__0__hz_atual=None, gpus__1__ligada_a_monitor=True, gpus__1__hz_atual=60, gpus__1__hz_max=60)
        r = rules.evaluate(inv)
        f = next(x for x in r["achados"] if x["id"] == "MON-01")
        self.assertEqual((f["severidade"], f["quem_faz"]), ("alta", "fisico"))

    def test_monitor_on_igpu_ignored_on_laptop(self):
        inv = pc(equipamento__notebook=True, gpus__0__ligada_a_monitor=False, gpus__1__ligada_a_monitor=True, gpus__1__hz_atual=144, gpus__1__hz_max=144)
        self.assertNotIn("MON-01", ids(rules.evaluate(inv)))

    def test_windows_at_60hz(self):
        r = rules.evaluate(pc(gpus__0__hz_atual=60))
        self.assertIn("MON-02", ids(r, "alta"))

    def test_60hz_monitor_is_not_a_problem(self):
        self.assertNotIn("MON-02", ids(rules.evaluate(pc(gpus__0__hz_atual=60, gpus__0__hz_max=60)), PROBLEMS))

    def test_ddr4_without_xmp_on_intel(self):
        inv = pc(cpu__nome="Intel(R) Core(TM) i5-12400F", cpu__fabricante="Intel", memoria__tipo="DDR4")
        for m in inv["memoria"]["modulos"]:
            m["configurado_mts"], m["modelo"] = 2133, "KF432C16BB/16"   # Kingston Fury DDR4-3200 rodando a 2133
        r = rules.evaluate(inv)
        f = next(x for x in r["achados"] if x["id"] == "RAM-01")
        self.assertEqual(f["severidade"], "alta")
        self.assertIn("XMP", f["titulo"])
        self.assertIn("3200", f["titulo"])

    def test_ddr5_expo_off_after_bios_reset(self):
        inv = copy.deepcopy(BASE)
        for m in inv["memoria"]["modulos"]:
            m["configurado_mts"] = 4800
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "RAM-01")
        self.assertEqual(f["severidade"], "alta")
        self.assertIn("EXPO", f["titulo"])

    def test_single_stick(self):
        inv = pc(memoria__quantidade_modulos=1, memoria__canais_identificados=1)
        inv["memoria"]["modulos"] = inv["memoria"]["modulos"][:1]
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "RAM-02")
        self.assertEqual((f["severidade"], f["quem_faz"]), ("alta", "compra"))

    def test_8gb(self):
        self.assertIn("RAM-03", ids(rules.evaluate(pc(memoria__total_gb=7.9)), PROBLEMS))

    def test_boost_disabled(self):
        inv = pc(boost={"desempenho_max_pct_do_base": 99, "amostras": [99, 99, 99], "boost_ativo_provavel": False})
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "CPU-01")
        self.assertEqual((f["severidade"], f["evidencia"]), ("alta", "medido"))
        self.assertIn("Core Performance Boost", f["titulo"] + f["porque"] + f["o_que_fazer"])

    def test_dual_ccd_x3d_on_ultimate_plan_gets_balanced_change(self):
        inv = pc(cpu__nome="AMD Ryzen 9 7950X3D 16-Core Processor", cpu__x3d_dois_ccds=True)
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "CPU-02")
        self.assertEqual(f["severidade"], "alta")
        self.assertEqual(f["mudancas"][0]["type"], "powerplan")
        self.assertEqual(f["mudancas"][0]["spec"]["Scheme"], rules.BALANCED)

    def test_single_ccd_x3d_keeps_plan(self):
        """O 7800X3D (1 CCD) não deve receber a regra dos X3D de 2 CCDs nem troca de plano."""
        r = rules.evaluate(BASE)
        self.assertNotIn("CPU-02", ids(r))
        self.assertNotIn("ENE-01", ids(r))

    def test_power_saver(self):
        f = next(x for x in rules.evaluate(pc(energia__plano_tipo="Economia de energia"))["achados"] if x["id"] == "ENE-01")
        self.assertEqual(f["mudancas"][0]["type"], "powerplan")

    def test_laptop_on_battery_and_gpu_preference(self):
        inv = pc(equipamento__notebook=True, equipamento__bateria={"presente": True, "na_tomada": False, "carga_pct": 50})
        inv["jogo"]["preferencia_gpu"] = []
        r = rules.evaluate(inv)
        self.assertIn("NOTE-01", ids(r, "alta"))
        f = next(x for x in r["achados"] if x["id"] == "NOTE-02")
        self.assertTrue(f["mudancas"])
        for m in f["mudancas"]:
            self.assertEqual(m["type"], "registry")
            self.assertTrue(m["spec"]["Path"].startswith("HKCU:"))
            self.assertTrue(m["spec"]["Name"].lower().endswith("\\rainbowsix.exe"))
            self.assertEqual(m["spec"]["Value"], "GpuPreference=2;")

    def test_laptop_rules_absent_on_desktop(self):
        r = rules.evaluate(BASE)
        self.assertFalse({"NOTE-01", "NOTE-02"} & ids(r))

    def test_amd_gpu_pc_has_no_nvidia_rules(self):
        inv = pc(nvidia={"presente": False}, nvidia_app={"servidor_agentes": "indisponível"})
        inv["gpus"][0].update({"nome": "AMD Radeon RX 7800 XT", "fabricante": "AMD", "tipo": "dedicada", "driver_data": "2025-01-01"})
        r = rules.evaluate(inv)
        self.assertFalse({"GPU-05", "GPU-03", "GPU-02", "JOGO-03"} & ids(r))
        self.assertIn("GPU-01", ids(r, PROBLEMS))   # driver antigo (data)
        self.assertEqual(r["erros_regras"], [])

    def test_vsync_on_reflex_off_rawinput_off_create_ini_changes(self):
        inv = copy.deepcopy(BASE)
        v = inv["jogo"]["configuracoes"]["valores"]
        v["DISPLAY_SETTINGS.VSync"], v["DISPLAY.NVReflex"], v["INPUT.RawInputMouseKeyboard"] = "1", "0", "0"
        r = rules.evaluate(inv)
        ch = {(m["spec"]["Section"], m["spec"]["Key"], m["spec"]["Value"]) for f in r["achados"] for m in f["mudancas"] if m["type"] == "ini"}
        self.assertEqual(ch, {("DISPLAY_SETTINGS", "VSync", "0"), ("DISPLAY", "NVReflex", "1"), ("INPUT", "RawInputMouseKeyboard", "1")})

    def test_security_off_never_suggests_disabling(self):
        r = rules.evaluate(pc(seguranca__hvci_rodando=False))
        f = next(x for x in r["achados"] if x["id"] == "SEG-01")
        self.assertEqual(f["mudancas"], [])
        self.assertIn("Religar", f["o_que_fazer"])

    def test_game_on_hdd_and_low_space(self):
        inv = copy.deepcopy(BASE)
        letter = inv["jogo"]["instalacoes"][0]["unidade"]
        vol = next(v for v in inv["armazenamento"]["volumes"] if v["letra"] == letter)
        vol["livre_gb"] = 5
        disk = next(d for d in inv["armazenamento"]["discos"] if str(d["id"]) == str(vol["disco"]))
        disk["tipo"] = "HDD"
        r = rules.evaluate(inv)
        self.assertTrue({"DISK-01", "DISK-02"} <= ids(r, PROBLEMS))

    def test_background_capture_and_game_mode(self):
        r = rules.evaluate(pc(windows_jogos__captura_segundo_plano=1, windows_jogos__game_mode=0))
        self.assertTrue({"WIN-01", "WIN-02"} <= ids(r, PROBLEMS))

    def test_old_bios(self):
        self.assertIn("BIOS-01", ids(rules.evaluate(pc(placa__bios_idade_meses=26))))

    def test_driver_update_available(self):
        r = rules.evaluate(pc(nvidia_app__atualizacao_disponivel=True, nvidia_app__drivers_recomendados=["999.99"]))
        self.assertIn("GPU-01", ids(r, "media"))


class Robustness(unittest.TestCase):
    def test_ac22_everything_unverified_does_not_crash(self):
        """AC-22: inventário com todas as seções 'nao_verificado' (PC estranho, sem permissão) não derruba o diagnóstico."""
        inv = {k: (copy.deepcopy(NV) if k != "meta" else v) for k, v in BASE.items()}
        r = rules.evaluate(inv)
        self.assertEqual(r["erros_regras"], [])
        self.assertFalse(ids(r, PROBLEMS) - {"TOOL-01"})   # sem dados, sem acusações

    def test_ac22_empty_inventory(self):
        r = rules.evaluate({})
        self.assertEqual(r["erros_regras"], [])

    def test_ac23_every_change_is_a_supported_safe_type(self):
        """AC-23: mudanças propostas só usam tipos do FpsSafety e nunca alvos de segurança."""
        inv = pc(cpu__nome="AMD Ryzen 9 9950X3D", cpu__x3d_dois_ccds=True, equipamento__notebook=True, windows_jogos__captura_segundo_plano=1,
                 windows_jogos__game_mode=0, energia__plano_tipo="Economia de energia")
        inv["jogo"]["preferencia_gpu"] = []
        v = inv["jogo"]["configuracoes"]["valores"]
        v["DISPLAY_SETTINGS.VSync"], v["DISPLAY.NVReflex"] = "1", "0"
        r = rules.evaluate(inv)
        changes = [m for f in r["achados"] for m in f["mudancas"]]
        self.assertGreaterEqual(len(changes), 5)
        for m in changes:
            self.assertIn(m["type"], {"ini", "registry", "powerplan", "service"})
            blob = json.dumps(m).lower()
            for bad in ("deviceguard", "hypervisor", "secureboot", "defender", "battleye", "beservice", "lsa", "\\ci\\"):
                self.assertNotIn(bad, blob)
            self.assertTrue(m.get("description"))

    def test_ac24_verdict(self):
        """AC-24: veredito 'indefinido' sem benchmark; 'nao' com alta pendente; 'sim' quando só restam itens sem ação."""
        self.assertEqual(rules.evaluate(BASE)["veredito"]["estado"], "indefinido")
        bench = {"metrics": {"gpu_busy_ratio": 0.99, "median_ms": 2.5, "p99_ms": 3.4, "sd_ms": 0.4, "avg_fps": 390}}
        self.assertEqual(rules.evaluate(pc(gpus__0__hz_atual=60), bench)["veredito"]["estado"], "nao")
        v = rules.verdict([rules.finding("X", "a", "info", "t", "p", "a", "nenhuma", "medido")], bench)
        self.assertEqual(v["estado"], "sim")

    def test_cap_detection(self):
        capped = {"metrics": {"gpu_busy_ratio": 0.6, "median_ms": 2.5, "p99_ms": 2.6, "sd_ms": 0.05, "avg_fps": 400}}
        free = {"metrics": {"gpu_busy_ratio": 0.99, "median_ms": 2.5, "p99_ms": 3.4, "sd_ms": 0.4, "avg_fps": 390}}
        self.assertAlmostEqual(rules.detect_cap(capped), 400.0)
        self.assertIsNone(rules.detect_cap(free))
        self.assertIn("CAP-01", ids(rules.evaluate(BASE, capped)))
        self.assertIn("LIM-01", ids(rules.evaluate(BASE, free)))

    def test_markdown_uses_board_vendor_manual(self):
        r = rules.evaluate(pc(boost={"desempenho_max_pct_do_base": 99, "boost_ativo_provavel": False}))
        md = rules.to_markdown(r, BASE)
        self.assertIn("Veredito", md)
        self.assertEqual(rules.board_vendor(BASE), "asus")
        self.assertEqual(rules.board_vendor(pc(placa__fabricante="Micro-Star International Co., Ltd.")), "msi")


class ReviewRegressions(unittest.TestCase):
    """Achados da revisão independente (I2–I5 e menores) — cada um vira teste para não voltar."""

    BENCH = {"metrics": {"gpu_busy_ratio": 0.99, "median_ms": 2.5, "p99_ms": 3.4, "sd_ms": 0.4, "avg_fps": 390}}

    def test_i2_optimized_nvidia_pc_reaches_sim(self):
        r = rules.evaluate(BASE, self.BENCH)
        self.assertEqual(r["veredito"]["estado"], "sim", r["veredito"])
        self.assertIn("GPU-05", ids(r, "info"))

    def test_i3_laptop_on_battery_no_bios_advice(self):
        inv = pc(equipamento__notebook=True, equipamento__bateria={"presente": True, "na_tomada": False},
                 boost={"desempenho_max_pct_do_base": 99, "boost_ativo_provavel": False})
        for m in inv["memoria"]["modulos"]:
            m["configurado_mts"], m["modelo"] = 4800, "M425R1GB4BB0-CQKOL"
        r = rules.evaluate(inv)
        self.assertNotIn("CPU-01", ids(r))
        self.assertNotIn("RAM-01", ids(r, PROBLEMS))
        for f in r["achados"]:
            self.assertNotIn("bios", (f.get("manual") or "").lower(), f["id"])

    def test_i3_laptop_plugged_boost_off_points_to_power_mode(self):
        inv = pc(equipamento__notebook=True, equipamento__bateria={"presente": True, "na_tomada": True},
                 boost={"desempenho_max_pct_do_base": 99, "boost_ativo_provavel": False})
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "CPU-01")
        self.assertEqual(f["severidade"], "media")
        self.assertIn("Modo de energia", f["o_que_fazer"])

    def test_i4_two_sticks_one_channel_label_is_only_a_low_confidence_check(self):
        r = rules.evaluate(pc(memoria__canais_identificados=1))
        f = next(x for x in r["achados"] if x["id"] == "RAM-02")
        self.assertEqual((f["severidade"], f["confianca"], f["evidencia"]), ("baixa", "baixa", "hipotese"))
        self.assertNotIn("RAM-02", ids(rules.evaluate(pc(memoria__canais_identificados=None))))

    def test_i5_unknown_secure_boot_is_not_an_accusation(self):
        r = rules.evaluate(pc(seguranca__secure_boot=None))
        self.assertNotIn("SEG-01", ids(r, PROBLEMS))
        r2 = rules.evaluate(pc(seguranca__secure_boot=0))
        f = next(x for x in r2["achados"] if x["id"] == "SEG-01")
        self.assertIn("Secure Boot", f["titulo"])
        self.assertNotIn("Integridade", f["titulo"])

    def test_rated_speed_from_part_number(self):
        self.assertEqual(rules.rated_speed("KF560C40-16", "DDR5"), 6000)
        self.assertEqual(rules.rated_speed("CMK32GX5M2B6000C36", "DDR5"), 6000)
        self.assertEqual(rules.rated_speed("F4-3600C16-8GVKC", "DDR4"), 3600)
        self.assertEqual(rules.rated_speed("KF432C16BB/16", "DDR4"), 3200)
        self.assertEqual(rules.rated_speed("BL2K16G36C16U4B", "DDR4"), 3600)
        self.assertIsNone(rules.rated_speed("M425R1GB4BB0-CQKOL", "DDR5"))
        self.assertIsNone(rules.rated_speed("", "DDR4"))

    def test_jedec_kit_without_known_part_is_medium_not_high(self):
        inv = pc(cpu__fabricante="Intel", memoria__tipo="DDR4")
        for m in inv["memoria"]["modulos"]:
            m["configurado_mts"], m["modelo"] = 2666, "99U5713-001.A00G"
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "RAM-01")
        self.assertEqual((f["severidade"], f["confianca"]), ("media", "media"))

    def test_note02_covers_multiexe_copies(self):
        inv = pc(equipamento__notebook=True)
        inv["jogo"]["preferencia_gpu"] = []
        f = next(x for x in rules.evaluate(inv)["achados"] if x["id"] == "NOTE-02")
        names = {m["spec"]["Name"].lower() for m in f["mudancas"]}
        self.assertTrue(any("multiexe" in n for n in names), names)
        self.assertTrue(all(n.endswith("\\rainbowsix.exe") for n in names))


class ReportVerdict(unittest.TestCase):
    def test_i1_report_uses_same_verdict_rule(self):
        """I1: diagnóstico final sem -Bench + comparação existente: alta pendente => 'Ainda não', nunca 'Quase'."""
        import shutil
        import tempfile
        import report
        d = tempfile.mkdtemp(prefix="fpsagent-rep-")
        try:
            os.makedirs(os.path.join(d, "snapshots")); os.makedirs(os.path.join(d, "reports"))
            res = rules.evaluate(pc(gpus__0__hz_atual=60))   # MON-02 alta, sem bench => indefinido
            self.assertEqual(res["veredito"]["estado"], "indefinido")
            with open(os.path.join(d, "snapshots", "diagnostico-1.json"), "w", encoding="utf-8") as f:
                json.dump(res, f)
            cmp_ = {"rows": [], "runs_a": ["a", "b"], "runs_b": ["c", "d"], "regra": "x"}
            with open(os.path.join(d, "reports", "comparacao-x.json"), "w", encoding="utf-8") as f:
                json.dump(cmp_, f)
            html_doc = report.build(d)
            self.assertIn("Ainda não", html_doc)
            self.assertNotIn("Quase lá", html_doc)
        finally:
            shutil.rmtree(d, ignore_errors=True)


class NoHastyConclusions(unittest.TestCase):
    """Feedback 2026-12-11: o que foi medido no PC de referência não vira recomendação para outro PC sem teste."""

    def _jogo(self, **vals):
        inv = copy.deepcopy(BASE)
        inv["jogo"]["configuracoes"]["valores"].update(vals)
        return rules.evaluate(inv)

    def test_reflex_mode_is_never_changed_without_ab_test(self):
        for v in ("1", "2"):
            f = next(x for x in self._jogo(**{"DISPLAY.NVReflex": v})["achados"] if x["id"] == "JOGO-03")
            self.assertEqual(f["severidade"], "info", v)
            self.assertEqual(f["mudancas"], [], v)          # nenhum modo imposto
            self.assertEqual(f["evidencia"], "hipotese", v)
            self.assertIn("benchmark", f["o_que_fazer"], v)

    def test_reflex_off_still_turns_on(self):
        f = next(x for x in self._jogo(**{"DISPLAY.NVReflex": "0"})["achados"] if x["id"] == "JOGO-03")
        self.assertEqual([m["spec"]["Value"] for m in f["mudancas"]], ["1"])

    def test_vsync_asks_about_gsync_first(self):
        f = next(x for x in self._jogo(**{"DISPLAY_SETTINGS.VSync": "1"})["achados"] if x["id"] == "JOGO-02")
        self.assertIn("G-SYNC", f["o_que_fazer"])
        self.assertNotEqual(f["severidade"], "alta")

    def test_reflex_info_does_not_block_verdict(self):
        r = self._jogo(**{"DISPLAY.NVReflex": "2"})
        self.assertNotIn("JOGO-03", ids(r, PROBLEMS))


if __name__ == "__main__":
    unittest.main()
