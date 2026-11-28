"""FPS Agent — relatório final visual (HTML autocontido, sem recursos externos).

  python report.py --data <pasta de dados> [--compare <comparacao.json>] [--extra <recomendacoes.md>] [--out <arquivo.html>]

Junta: diagnóstico do início e do fim, comparação estatística antes × depois, mudanças automáticas (ledger),
mudanças manuais (journal) e as recomendações finais escritas pelo agente (--extra).
Regra: número medido aparece como medido; o que não foi medido aparece como "não medido" — nunca estimado como se fosse.
"""
import argparse
import datetime as dt
import glob
import html
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rules  # noqa: E402  (mesma regra de veredito do diagnóstico)

E = html.escape
SEV_ICON = {"alta": "🔴", "media": "🟠", "baixa": "🟡", "info": "ℹ️", "ok": "✅"}
VERDICT = {"melhora": ("Melhorou", "good"), "piora": ("Piorou", "bad"), "inconclusivo": ("Igual (dentro da variação)", "neutral"),
           "dados_insuficientes": ("Poucas medições", "neutral"), "sem_dados": ("Sem dados", "neutral")}
STATE = {"sim": ("Sim — perto do máximo", "good"), "quase": ("Quase lá", "warn"), "nao": ("Ainda não", "bad"), "indefinido": ("Sem medição suficiente", "neutral")}


def load_json(p):
    with open(p, encoding="utf-8-sig") as f:
        return json.load(f)


def read_jsonl(p):
    out = []
    if os.path.exists(p):
        with open(p, encoding="utf-8-sig") as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        out.append(json.loads(line))
                    except ValueError:
                        pass   # linha truncada: o ledger tolera (R-13)
    return out


def ledger_changes(data):
    by = {}
    for r in read_jsonl(os.path.join(data, "ledger.jsonl")):
        ev, i = r.get("event"), r.get("id")
        if ev == "prepare":
            by[i] = {"id": i, "conjunto": r.get("changeSet"), "tipo": r.get("type"), "descricao": r.get("description"), "status": "preparado", "quando": r.get("ts")}
        elif i in by and ev in ("apply", "restore"):
            by[i]["status"] = r.get("status")
    return list(by.values())


def md_to_html(text):
    """Markdown mínimo (títulos, listas, negrito, parágrafos) — conteúdo escrito pelo agente."""
    out, in_list = [], False
    for raw in text.splitlines():
        line = raw.rstrip()
        b = lambda s: re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", E(s))  # noqa: E731
        if re.match(r"^\s*[-*] ", line):
            if not in_list:
                out.append("<ul>"); in_list = True
            out.append(f"<li>{b(re.sub(r'^\s*[-*] ', '', line))}</li>")
            continue
        if in_list:
            out.append("</ul>"); in_list = False
        m = re.match(r"^(#{1,3}) (.+)", line)
        if m:
            out.append(f"<h3>{b(m.group(2))}</h3>")
        elif line.strip():
            out.append(f"<p>{b(line)}</p>")
    if in_list:
        out.append("</ul>")
    return "\n".join(out)


def fmt(x, d=1):
    return "—" if x is None else f"{x:.{d}f}".replace(".", ",")


def bars_svg(rows):
    """Barras antes × depois para FPS médio, 1% e 0,1% low (mesma escala, rótulos diretos)."""
    data = [(r["label"], r["a"]["mean"], r["b"]["mean"]) for r in rows if r.get("metric") in ("avg_fps", "low1_fps", "low01_fps") and "a" in r]
    if not data:
        return ""
    mx = max(max(a, b) for _, a, b in data) or 1
    w, rowh, left = 640, 64, 120
    h = rowh * len(data) + 30
    parts = [f'<svg viewBox="0 0 {w} {h}" role="img" aria-label="FPS antes e depois">']
    for i, (lab, a, b) in enumerate(data):
        y = 10 + i * rowh
        for j, (v, cls, name) in enumerate(((a, "bar-a", "Antes"), (b, "bar-b", "Depois"))):
            bw = (w - left - 90) * v / mx
            yy = y + j * 24
            parts.append(f'<rect class="{cls}" x="{left}" y="{yy}" width="{bw:.1f}" height="20" rx="3"/>')
            parts.append(f'<text class="val" x="{left + bw + 6:.1f}" y="{yy + 15}">{name}: {fmt(v)}</text>')
        parts.append(f'<text class="lab" x="0" y="{y + 27}">{E(lab)}</text>')
    parts.append("</svg>")
    return "".join(parts)


CSS = """
:root{--bg:#f7f7f5;--fg:#1b1b1a;--muted:#5c5b57;--card:#fff;--line:#e4e2dd;--a:#9a9891;--b:#2563eb;--good:#15803d;--bad:#b91c1c;--warn:#a16207;--neutral:#57534e}
@media (prefers-color-scheme:dark){:root{--bg:#121211;--fg:#ecebe7;--muted:#a8a59d;--card:#1c1c1a;--line:#2e2d2a;--a:#6f6d67;--b:#60a5fa;--good:#4ade80;--bad:#f87171;--warn:#facc15;--neutral:#a8a59d}}
*{box-sizing:border-box}body{background:var(--bg);color:var(--fg);font:15px/1.55 system-ui,Segoe UI,sans-serif;margin:0 auto;padding:16px;max-width:980px}
h1{font-size:24px;margin:8px 0 4px}h2{font-size:18px;margin:28px 0 10px}h3{font-size:15px;margin:16px 0 6px}.muted{color:var(--muted)}
.hero{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:18px;margin:14px 0}
.state{font-size:22px;font-weight:700}.good{color:var(--good)}.bad{color:var(--bad)}.warn{color:var(--warn)}.neutral{color:var(--neutral)}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:10px}
.card{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:12px}.card .big{font-size:22px;font-weight:700}
table{border-collapse:collapse;width:100%;background:var(--card);border-radius:10px;overflow:hidden}td,th{border-bottom:1px solid var(--line);padding:8px 10px;text-align:left;vertical-align:top}
th{font-size:13px;color:var(--muted);font-weight:600}.wrap{overflow-x:auto}
svg{width:100%;height:auto;background:var(--card);border:1px solid var(--line);border-radius:10px;padding:8px}
.bar-a{fill:var(--a)}.bar-b{fill:var(--b)}svg text{fill:var(--fg);font-size:13px}svg .lab{font-weight:600}
.tag{display:inline-block;font-size:12px;padding:1px 8px;border-radius:99px;border:1px solid var(--line);color:var(--muted)}
footer{margin:32px 0 8px;font-size:12px;color:var(--muted)}
"""


def build(data, compare_path=None, extra_path=None):
    snaps = os.path.join(data, "snapshots")
    diags = sorted(glob.glob(os.path.join(snaps, "diagnostico-*.json")), key=os.path.getmtime)
    if not diags:
        raise SystemExit("Nenhum diagnóstico encontrado — rode 'fpsagent.ps1 diagnose' antes do relatório.")
    # Jornada atual = diagnósticos depois do último relatório final (uma jornada antiga não vira o "antes" desta).
    finals = sorted(glob.glob(os.path.join(data, "reports", "relatorio-final-*.html")), key=os.path.getmtime)
    if finals:
        cur = [d for d in diags if os.path.getmtime(d) > os.path.getmtime(finals[-1])]
        diags = cur or diags[-1:]
    first, last = load_json(diags[0]), load_json(diags[-1])
    if not compare_path:
        cands = sorted(glob.glob(os.path.join(data, "reports", "comparacao-*.json")), key=os.path.getmtime)   # pela data, não pelo nome
        compare_path = cands[-1] if cands else None
    cmpd = load_json(compare_path) if compare_path else None
    changes = ledger_changes(data)
    journal = read_jsonl(os.path.join(data, "journal.jsonl"))
    extra = open(extra_path, encoding="utf-8-sig").read() if extra_path and os.path.exists(extra_path) else ""

    pc = last.get("resumo_pc", {})
    ver = last.get("veredito", {})
    if cmpd and ver.get("estado") == "indefinido":
        # O diagnóstico final foi feito sem -Bench, mas houve medição: recalcula pela MESMA regra (R-25) — alta pendente = "nao".
        ver = rules.verdict(last.get("achados", []), bench=True)
    st_key = ver.get("estado", "indefinido")
    st_txt, st_cls = STATE.get(st_key, STATE["indefinido"])
    H = [f"<!doctype html><html lang='pt-BR'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>",
         f"<title>Relatório FPS Agent</title><style>{CSS}</style></head><body>",
         "<h1>Seu PC no Rainbow Six Siege — antes e depois</h1>",
         f"<div class='muted'>{E(pc.get('cpu') or '')} · {E(pc.get('gpu') or '')} · {E(pc.get('ram') or '')} · {E(pc.get('monitor') or '')}</div>",
         "<div class='hero'><div class='muted'>Meu PC está perto do máximo que o hardware permite?</div>",
         f"<div class='state {st_cls}'>{E(st_txt)}</div><div>{E(ver.get('texto', ''))}</div></div>"]

    H.append("<h2>Quanto ganhou (medido)</h2>")
    if cmpd:
        rows = cmpd.get("rows", [])
        H.append("<div class='cards'>")
        for r in rows:
            if r.get("metric") not in ("avg_fps", "low1_fps", "low01_fps", "stutter_pct") or "a" not in r:
                continue
            vt, vc = VERDICT.get(r["verdict"], (r["verdict"], "neutral"))
            unit = "%" if r["metric"] == "stutter_pct" else " FPS"
            H.append(f"<div class='card'><div class='muted'>{E(r['label'])}</div><div class='big'>{fmt(r['a']['mean'])} → {fmt(r['b']['mean'])}{unit}</div>"
                     f"<div class='{vc}'>{E(vt)} ({'+' if r['delta_pct'] >= 0 else ''}{fmt(r['delta_pct'])}%)</div></div>")
        H.append("</div>")
        H.append(bars_svg(rows))
        H.append(f"<p class='muted'>{E(cmpd.get('regra', ''))} Execuções: {len(cmpd.get('runs_a', []))} antes, {len(cmpd.get('runs_b', []))} depois — benchmark do próprio jogo, mesmo trecho.</p>")
    else:
        H.append("<p class='warn'>Sem comparação antes × depois: o ganho não foi medido.</p>")

    def find_table(fs, title):
        rows = [f for f in fs if f["severidade"] in ("alta", "media", "baixa")]
        if not rows:
            return f"<h2>{title}</h2><p class='good'>Nada pendente.</p>"
        t = [f"<h2>{title}</h2><div class='wrap'><table><tr><th></th><th>Item</th><th>Por quê</th><th>Quem faz</th></tr>"]
        for f in rows:
            t.append(f"<tr><td>{SEV_ICON[f['severidade']]}</td><td><b>{E(f['titulo'])}</b></td><td>{E(f['porque'])}</td><td>{E(f['quem_faz_texto'])}</td></tr>")
        t.append("</table></div>")
        return "".join(t)

    H.append(find_table(first.get("achados", []), "O que encontramos no começo"))

    H.append("<h2>O que foi feito</h2>")
    items = [c for c in changes if c["status"] in ("applied", "restored", "verify_failed", "apply_failed_rolled_back")]
    if items or journal:
        H.append("<div class='wrap'><table><tr><th>Mudança</th><th>Como</th><th>Situação</th></tr>")
        lab = {"applied": "Mantida", "restored": "Desfeita (não ajudou ou a pedido)", "verify_failed": "Aplicada com divergência — revisar", "apply_failed_rolled_back": "Falhou e foi desfeita automaticamente"}
        for c in items:
            H.append(f"<tr><td>{E(c['descricao'] or '')}</td><td><span class='tag'>automática · {E(c['tipo'] or '')}</span></td><td>{E(lab.get(c['status'], c['status']))}</td></tr>")
        for n in journal:
            H.append(f"<tr><td>{E(n.get('titulo') or '')}<div class='muted'>antes: {E(str(n.get('antes') or '—'))} · depois: {E(str(n.get('depois') or '—'))}</div></td>"
                     f"<td><span class='tag'>manual</span></td><td>{E(str(n.get('status') or ''))}</td></tr>")
        H.append("</table></div>")
    else:
        H.append("<p class='muted'>Nenhuma mudança registrada.</p>")

    H.append(find_table(last.get("achados", []), "O que ainda pode melhorar"))
    oks = [f["titulo"] for f in last.get("achados", []) if f["severidade"] == "ok"]
    if oks:
        H.append("<h2>Já está certo</h2><ul>" + "".join(f"<li>{E(o)}</li>" for o in oks) + "</ul>")
    if extra:
        H.append("<h2>Recomendações finais</h2>" + md_to_html(extra))
    H.append(f"<footer>FPS Agent · gerado em {dt.datetime.now():%d/%m/%Y %H:%M} · medido com PresentMon (Intel) no benchmark do jogo. "
             "Latência total clique→tela não é medida (exige hardware dedicado). Diagnósticos: "
             f"{E(os.path.basename(diags[0]))} → {E(os.path.basename(diags[-1]))}.</footer></body></html>")
    return "\n".join(H)


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True)
    ap.add_argument("--compare")
    ap.add_argument("--extra")
    ap.add_argument("--out")
    a = ap.parse_args(argv)
    doc = build(a.data, a.compare, a.extra)
    out = a.out or os.path.join(a.data, "reports", f"relatorio-final-{dt.datetime.now():%Y%m%d-%H%M%S}.html")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        f.write(doc)
    print("Relatório final:", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
