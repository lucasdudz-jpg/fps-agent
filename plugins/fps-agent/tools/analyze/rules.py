"""FPS Agent — motor de regras do diagnóstico (stdlib apenas).

Lê o inventário (Get-Inventory.ps1) e, opcionalmente, o resumo de um benchmark (analyze.py run), e devolve
achados determinísticos: o mesmo PC gera sempre o mesmo diagnóstico, independente do modelo de IA.

  python rules.py <inventory.json> [--bench <summary.json>] [--out <pasta>]

Cada achado diz: o que foi visto (dados), quanto importa (severidade), quem faz (agente/usuário/físico),
como corrigir e desfazer, e o NÍVEL DE EVIDÊNCIA — o agente nunca apresenta hipótese como medição.
"""
import argparse
import datetime as dt
import json
import os
import re
import sys

SEV_ORDER = {"alta": 0, "media": 1, "baixa": 2, "info": 3, "ok": 4}
EVID = {
    "medido": "medido no PC de referência do projeto (1 PC: Ryzen 7 7800X3D + RTX 4070, 2026-11)",
    "oficial": "documentação oficial do fabricante/Microsoft/Ubisoft",
    "consenso": "consenso técnico de testes independentes",
    "hipotese": "hipótese — só vale depois de medir neste PC",
}
QUEM = {
    "agente": "o agente faz (com sua aprovação)",
    "assistido": "o agente guia na tela, passo a passo",
    "manual": "você faz, com manual simples",
    "fisico": "ação física no PC",
    "compra": "upgrade de peça (opcional)",
    "nenhuma": "nada a fazer",
}
BALANCED = "381b4222-f694-41f0-9685-ff5bb260df2e"
GPU_PREF_KEY = "HKCU:\\Software\\Microsoft\\DirectX\\UserGpuPreferences"
# Suítes de RGB/utilitários que costumam rodar o tempo todo. Só sugerimos desativar SE o usuário não usa.
BACKGROUND_SUITES = {
    "ArmouryCrate": "ASUS Armoury Crate", "ArmouryCrateService": "ASUS Armoury Crate", "ROG Live Service": "ASUS ROG Live",
    "iCUE": "Corsair iCUE", "CorsairService": "Corsair iCUE", "LGHUB": "Logitech G HUB", "lghub_agent": "Logitech G HUB",
    "RazerAppEngine": "Razer Synapse", "Razer Synapse Service": "Razer Synapse", "SteelSeriesGG": "SteelSeries GG",
    "NZXT CAM": "NZXT CAM", "LianLiConnect": "Lian Li L-Connect", "MSI.CentralServer": "MSI Center", "GCC": "Gigabyte Control Center",
    "Overwolf": "Overwolf", "wallpaper32": "Wallpaper Engine", "wallpaper64": "Wallpaper Engine",
}
OVERLAY_TOOLS = {"RTSS": "RivaTuner Statistics Server", "MSIAfterburner": "MSI Afterburner"}  # policy-allow:overlay-detect (só DETECTA, nunca executa)


def g(d, *path, default=None):
    """Acesso seguro: seção 'nao_verificado' ou chave ausente => default."""
    cur = d
    for p in path:
        if isinstance(cur, dict):
            if cur.get("status") == "nao_verificado":
                return default
            cur = cur.get(p)
        elif isinstance(cur, list) and isinstance(p, int):
            cur = cur[p] if -len(cur) <= p < len(cur) else None
        else:
            return default
        if cur is None:
            return default
    if isinstance(cur, dict) and cur.get("status") == "nao_verificado":
        return default
    return cur


def num(x):
    try:
        return float(str(x).replace(",", "."))
    except (TypeError, ValueError):
        return None


def as_list(x):
    if x is None:
        return []
    return x if isinstance(x, list) else [x]


def finding(fid, area, sev, titulo, porque, acao, quem, evid, dados=None, mudancas=None, manual=None, reverter=None,
            validar=None, confianca="alta"):
    return {"id": fid, "area": area, "severidade": sev, "titulo": titulo, "porque": porque, "o_que_fazer": acao,
            "quem_faz": quem, "quem_faz_texto": QUEM[quem], "evidencia": evid, "evidencia_texto": EVID[evid],
            "confianca": confianca, "dados": dados or {}, "mudancas": mudancas or [], "manual": manual,
            "reverter": reverter, "validar": validar}


def ini_change(key_full, value, why):
    sec, key = key_full.split(".", 1)
    return {"type": "ini", "spec": {"Section": sec, "Key": key, "Value": str(value)}, "description": why}


# ------------------------------------------------------------------ contexto derivado

def context(inv):
    gpus = [x for x in as_list(g(inv, "gpus")) if isinstance(x, dict)]
    dedicated = [x for x in gpus if x.get("tipo") == "dedicada"]
    integrated = [x for x in gpus if x.get("tipo") == "integrada"]
    connected = [x for x in gpus if x.get("ligada_a_monitor")]
    main_gpu = (dedicated or gpus or [{}])[0]
    ini = g(inv, "jogo", "configuracoes", "valores", default={}) or {}
    disp = connected[0] if connected else {}
    return {
        "notebook": bool(g(inv, "equipamento", "notebook", default=False)),
        "gpus": gpus, "dedicated": dedicated, "integrated": integrated, "connected": connected,
        "main_gpu": main_gpu, "gpu_vendor": main_gpu.get("fabricante"), "nvidia": bool(g(inv, "nvidia", "presente", default=False)),
        "hz_now": num(disp.get("hz_atual")), "hz_max": num(disp.get("hz_max")),
        "ini": ini, "cpu_name": g(inv, "cpu", "nome", default="") or "", "cpu_vendor": g(inv, "cpu", "fabricante"),
    }


# ------------------------------------------------------------------ regras

def r_security(inv, c):
    sb, hvci, vbs = g(inv, "seguranca", "secure_boot"), g(inv, "seguranca", "hvci_rodando"), g(inv, "seguranca", "vbs_status")
    if sb is None and hvci is None:
        return None
    ok = (sb == 1 and hvci is True)
    dados = {"secure_boot": sb, "integridade_memoria_hvci": hvci, "vbs_status": vbs, "tpm": g(inv, "seguranca", "tpm")}
    if ok:
        return finding("SEG-01", "Segurança", "ok", "Proteções exigidas pela ranqueada estão ligadas",
                       "Secure Boot e Integridade de Memória ligados: exigência da Ubisoft para a Legend Division. Nunca desligue para ganhar FPS.",
                       "Manter como está.", "nenhuma", "oficial", dados)
    # Só acusa o que foi LIDO como desligado (R-23: dado não verificado nunca vira acusação — revisão I5).
    faltam = [n for n, off in (("Secure Boot", sb is not None and sb != 1), ("Integridade de Memória", hvci is False)) if off]
    if not faltam:
        return None
    return finding("SEG-01", "Segurança", "media", "Proteção exigida pela ranqueada está desligada: " + ", ".join(faltam),
                   "Sem isso a Ubisoft bloqueia a Legend Division (ranqueada). Não muda FPS de forma relevante.",
                   "Religar (Integridade de Memória: Segurança do Windows → Segurança do dispositivo → Isolamento de núcleo; Secure Boot: na BIOS).",
                   "manual", "oficial", dados, manual="manuais/bios-<fabricante>.md (não mexa em nada além disso)")


def r_monitor_on_igpu(inv, c):
    if c["notebook"] or not c["dedicated"] or not c["connected"]:
        return None
    if any(x.get("tipo") == "dedicada" for x in c["connected"]):
        return None
    if any(x.get("tipo") == "integrada" for x in c["connected"]):
        return finding("MON-01", "Monitor", "alta", "O monitor está ligado na placa-mãe, não na placa de vídeo",
                       "Assim quem desenha o jogo é o vídeo integrado do processador — muito mais fraco. É o erro que mais derruba FPS.",
                       "Com o PC desligado, passe o cabo do monitor para a saída da placa de vídeo (as entradas mais baixas, na horizontal, atrás do gabinete).",
                       "fisico", "consenso", {"ligado_em": [x.get("nome") for x in c["connected"]], "placa_dedicada": [x.get("nome") for x in c["dedicated"]]},
                       manual="manuais/windows.md (cabo do monitor)", validar="Diagnóstico de novo: a placa dedicada deve aparecer como 'ligada a monitor'.")
    return None


def r_refresh(inv, c):
    now, mx = c["hz_now"], c["hz_max"]
    if not now or not mx:
        return None
    if mx >= 75 and now < mx - 1.5:
        return finding("MON-02", "Monitor", "alta", f"O Windows está usando o monitor a {now:.0f} Hz, mas ele aguenta {mx:.0f} Hz",
                       "Você vê só uma parte dos quadros que o PC gera: a imagem fica menos fluida e com mais atraso.",
                       f"Configurações → Sistema → Tela → Tela avançada → Taxa de atualização → {mx:.0f} Hz.",
                       "manual", "oficial", {"hz_atual": now, "hz_max": mx}, manual="manuais/windows.md (taxa de atualização)",
                       reverter="Escolher o valor anterior no mesmo menu.", validar="Diagnóstico de novo: hz_atual = hz_max.")
    return finding("MON-02", "Monitor", "ok", f"Monitor na taxa máxima ({now:.0f} Hz)", "Nada a fazer.", "—", "nenhuma", "oficial", {"hz_atual": now, "hz_max": mx})


def r_game_refresh(inv, c):
    rr, mx = num(c["ini"].get("DISPLAY_SETTINGS.RefreshRate")), c["hz_max"]
    if rr is None or not mx or mx < 75:
        return None
    if rr < mx - 1.5:
        return finding("JOGO-01", "Jogo", "media", f"O Siege está configurado para {rr:.0f} Hz (monitor aguenta {mx:.0f} Hz)",
                       "O jogo envia a imagem numa taxa menor que a do monitor.",
                       f"No jogo: Opções → Tela → Taxa de atualização → a maior ({mx:.0f} Hz).",
                       "manual", "oficial", {"ini_RefreshRate": rr, "monitor_hz_max": mx},
                       reverter="Voltar o valor anterior no mesmo menu.", confianca="media")
    return None


def r_vsync(inv, c):
    v = c["ini"].get("DISPLAY_SETTINGS.VSync")
    if v is None or str(v).strip() in ("0",):
        return None
    # Não dá para saber pelo inventário se o G-SYNC/FreeSync está ligado. Com ele, V-Sync + Reflex é uma combinação
    # recomendada pela NVIDIA (sem cortes na imagem) — então isto é uma escolha do jogador, não um erro (feedback 2026-12-11).
    return finding("JOGO-02", "Jogo", "baixa", "V-Sync está ligado no jogo",
                   "Sem G-SYNC/FreeSync, o V-Sync segura os quadros esperando o monitor e aumenta o atraso. Com G-SYNC/FreeSync "
                   "ligado, V-Sync + Reflex é uma combinação recomendada pela NVIDIA: imagem sem cortes e atraso baixo.",
                   "Antes de mudar, pergunte se o monitor está com G-SYNC/FreeSync ligado. Se não estiver: desligar o V-Sync. "
                   "Se estiver: é escolha do jogador; se ele quiser, compare os dois no benchmark.",
                   "agente", "oficial", {"VSync": v},
                   mudancas=[ini_change("DISPLAY_SETTINGS.VSync", 0, "Desligar V-Sync (menos atraso de entrada, sem G-SYNC/FreeSync)")],
                   reverter=f"Restaurar a mudança (volta VSync={v}).", validar="Ler o arquivo de novo: VSync=0.",
                   confianca="media")


def r_reflex(inv, c):
    if c["gpu_vendor"] != "NVIDIA":
        return None
    v = str(c["ini"].get("DISPLAY.NVReflex", "")).strip()
    if v == "0":
        return finding("JOGO-03", "Jogo", "media", "NVIDIA Reflex está desligado",
                       "O Reflex reduz o atraso entre o clique e a tela, principalmente quando a placa de vídeo está no limite.",
                       "Ligar o Reflex (modo 'Ativado'). O agente altera o arquivo com o jogo fechado. Depois, se quiser, "
                       "testamos 'Ativado' x 'Ativado + Boost' no benchmark.",
                       "agente", "oficial", {"NVReflex": v},
                       mudancas=[ini_change("DISPLAY.NVReflex", 1, "Ligar NVIDIA Reflex (Ativado)")],
                       reverter="Restaurar a mudança (volta NVReflex=0).")
    if v in ("1", "2"):
        # Não recomendar um modo sem medir NESTE PC: o resultado do PC de referência (Boost −1,6%) é de 1 PC só
        # (feedback 2026-12-11). Sem mudança proposta: só o teste A/B decide.
        atual = "Ativado + Boost" if v == "2" else "Ativado"
        return finding("JOGO-03", "Jogo", "info", f"Reflex em '{atual}': o melhor modo só o benchmark diz",
                       "'Ativado' e 'Ativado + Boost' rendem diferente de PC para PC. No PC de referência o 'Ativado' deu 1,6% "
                       "mais FPS que o Boost; em outros PCs pode ser o contrário.",
                       "Opcional: testar os dois modos no benchmark (aquecimento + 2 rodadas cada) e manter o que medir melhor. "
                       "Não trocar sem medir.",
                       "agente", "hipotese", {"NVReflex": v}, confianca="media")
    return None


def r_raw_input(inv, c):
    v = str(c["ini"].get("INPUT.RawInputMouseKeyboard", "")).strip()
    if v != "0":
        return None
    return finding("JOGO-04", "Jogo", "baixa", "Raw Input do mouse está desligado",
                   "Com Raw Input o jogo lê o mouse direto, sem o processamento do Windows: mira mais consistente. Não muda FPS.",
                   "Ligar o Raw Input (o agente altera o arquivo com o jogo fechado).", "agente", "consenso", {"RawInputMouseKeyboard": v},
                   mudancas=[ini_change("INPUT.RawInputMouseKeyboard", 1, "Ligar Raw Input do mouse")], reverter="Restaurar a mudança.")


def r_fps_limit(inv, c):
    v = num(c["ini"].get("DISPLAY.FPSLimit"))
    if not v or v <= 0:
        return None
    mx = c["hz_max"] or 0
    if mx and v < mx - 1:
        return finding("JOGO-05", "Jogo", "media", f"Limite de FPS do jogo ({v:.0f}) está abaixo da taxa do monitor ({mx:.0f} Hz)",
                       "Você deixa de ver quadros que o monitor conseguiria mostrar.",
                       "Subir ou tirar o limite no jogo (Opções → Tela → Limite de FPS).", "manual", "consenso", {"FPSLimit": v, "monitor_hz_max": mx},
                       confianca="media")
    return finding("JOGO-05", "Jogo", "info", f"Limite de FPS do jogo em {v:.0f}",
                   "Para jogar está ok. Para MEDIR, o limite precisa estar desligado (senão todas as medições batem no teto).",
                   "Desligar só durante o benchmark e voltar depois.", "manual", "medido", {"FPSLimit": v})


def r_nvidia_driver(inv, c):
    if not c["nvidia"]:
        return None
    upd = g(inv, "nvidia_app", "atualizacao_disponivel")
    ver = g(inv, "nvidia", "driver_version") or g(inv, "nvidia_app", "driver_instalado")
    if upd is True:
        return finding("GPU-01", "Placa de vídeo", "media", f"Há driver NVIDIA mais novo que o {ver}",
                       "Drivers novos trazem correções e às vezes desempenho. No PC de referência a atualização fez parte de um pacote que deu +1,8% de FPS.",
                       "NVIDIA App → Drivers → Baixar → Instalação expressa (mantém suas configurações).", "assistido", "medido",
                       {"driver": ver, "recomendados": g(inv, "nvidia_app", "drivers_recomendados")}, manual="manuais/nvidia.md (atualizar driver)",
                       reverter="NVIDIA App → Drivers → reverter, ou reinstalar a versão anterior do site oficial.")
    if upd is False:
        return finding("GPU-01", "Placa de vídeo", "ok", f"Driver NVIDIA em dia ({ver})", "Nada a fazer.", "—", "nenhuma", "oficial", {"driver": ver})
    date = c["main_gpu"].get("driver_data")
    try:
        age = (dt.date.today() - dt.date.fromisoformat(date)).days if date else None
    except ValueError:
        age = None
    if age is not None and age > 120:
        return finding("GPU-01", "Placa de vídeo", "baixa", f"Driver de vídeo com {age // 30} meses",
                       "Não deu para consultar o NVIDIA App; pela data, provavelmente há versão mais nova.",
                       "Conferir no NVIDIA App → Drivers.", "assistido", "consenso", {"driver": ver, "data": date}, manual="manuais/nvidia.md (atualizar driver)")
    return None


def r_other_gpu_driver(inv, c):
    if c["nvidia"] or c["gpu_vendor"] not in ("AMD", "Intel") or not c["dedicated"]:
        return None
    date = c["main_gpu"].get("driver_data")
    try:
        age = (dt.date.today() - dt.date.fromisoformat(date)).days if date else None
    except ValueError:
        age = None
    if age is None or age <= 120:
        return None
    app = "AMD Software: Adrenalin" if c["gpu_vendor"] == "AMD" else "Intel Graphics Software"
    return finding("GPU-01", "Placa de vídeo", "baixa", f"Driver de vídeo com {age // 30} meses",
                   "Drivers novos trazem correções e às vezes desempenho.", f"Atualizar pelo {app}.", "manual", "consenso",
                   {"driver": c["main_gpu"].get("driver"), "data": date}, manual="manuais/amd-intel-gpu.md")


def r_pcie(inv, c):
    if not c["nvidia"]:
        return None
    cur, mx = num(g(inv, "nvidia", "pcie.link.width.current")), num(g(inv, "nvidia", "pcie.link.width.max"))
    if not cur or not mx or cur >= mx or c["notebook"]:
        return None
    return finding("GPU-02", "Placa de vídeo", "media", f"Placa de vídeo usando x{cur:.0f} de x{mx:.0f} linhas",
                   "Encaixe no slot errado ou mal encaixada pode limitar a placa.",
                   "Com o PC desligado: conferir se a placa está no slot de cima (o mais longo, perto do processador) e bem encaixada.",
                   "fisico", "consenso", {"largura_atual": cur, "largura_max": mx}, confianca="media")


def r_rebar(inv, c):
    if not c["nvidia"] or c["notebook"]:
        return None
    bar = num(g(inv, "nvidia", "bar1_total_mib"))
    if bar is None or bar > 256:
        return None
    return finding("GPU-03", "Placa de vídeo", "baixa", "Resizable BAR parece desligado",
                   "A NVIDIA cita ganhos de até ~10% em alguns jogos; no Siege não há medição oficial.",
                   "Ligar na BIOS (Above 4G Decoding + Re-Size BAR). Só vale se você já for entrar na BIOS por outro motivo.",
                   "manual", "oficial", {"bar1_mib": bar}, manual="manuais/bios-<fabricante>.md (Resizable BAR)", confianca="media")


def r_nvidia_panel(inv, c):
    if not c["nvidia"]:
        return None
    # "info": é uma conferência, não um problema detectado — não pode impedir o veredito "sim" (revisão I2).
    return finding("GPU-05", "Placa de vídeo", "info", "Conferir 3 ajustes do painel da NVIDIA",
                   "No PC de referência havia filtro com IA ligado e cache de shaders desligado sem ninguém saber (parte do pacote de +1,8%). Não há como ler isso automaticamente.",
                   "NVIDIA App → Gráficos → Configurações globais: Shader Cache = Padrão do driver (nunca Desativado); RTX Dynamic Vibrance = Desligado; anotar o 'Taxa máxima de quadros'.",
                   "assistido", "medido", {}, manual="manuais/nvidia.md", reverter="Voltar cada opção ao valor anotado antes.")


def r_boost(inv, c):
    ok = g(inv, "boost", "boost_ativo_provavel")
    if ok is None:
        return None
    pct = g(inv, "boost", "desempenho_max_pct_do_base")
    if ok:
        return finding("CPU-01", "Processador", "ok", f"Boost do processador funcionando ({pct}% do clock base sob carga)", "Nada a fazer.", "—", "nenhuma", "medido", {"pct": pct})
    nome = "Core Performance Boost" if c["cpu_vendor"] == "AMD" else "Turbo Boost"
    if c["notebook"]:
        # Notebook: o boost costuma ser limitado pelo modo de energia do Windows/app do fabricante, não pela BIOS (revisão I3).
        if g(inv, "equipamento", "bateria", "na_tomada", default=True) is False:
            return None
        return finding("CPU-01", "Processador", "media", "O processador não acelerou acima do clock base no teste",
                       "Em notebook isso costuma ser o modo de energia (Windows ou app do fabricante em 'Silencioso'/'Economia').",
                       "Na tomada: Configurações → Sistema → Energia → Modo de energia = Melhor desempenho; no app do fabricante, modo Desempenho/Turbo.",
                       "manual", "consenso", {"pct_do_base": pct}, manual="manuais/windows.md (notebook na tomada + modo de energia)", confianca="media")
    return finding("CPU-01", "Processador", "alta", "O processador não está acelerando acima do clock base",
                   f"Com o {nome} desligado o processador fica preso no clock mínimo. No PC de referência estava assim (4,2 GHz em vez de ~4,75).",
                   f"Ligar '{nome}' na BIOS (normalmente fica em Auto/Ativado).", "manual", "medido", {"pct_do_base": pct},
                   manual="manuais/bios-<fabricante>.md (boost do processador)", reverter=f"BIOS → {nome} = Disabled.",
                   validar="Diagnóstico de novo: boost acima de ~102% do base.", confianca="alta")


def r_x3d_dual(inv, c):
    if not g(inv, "cpu", "x3d_dois_ccds", default=False):
        return None
    plan = g(inv, "energia", "plano_guid")
    tipo = g(inv, "energia", "plano_tipo")
    svc = g(inv, "drivers_plataforma", "amd_3dvcache_servico")
    gm = g(inv, "windows_jogos", "game_mode")
    problemas, mud = [], []
    if plan and plan != BALANCED:
        problemas.append(f"plano de energia '{tipo}' (precisa ser Equilibrado)")
        mud.append({"type": "powerplan", "spec": {"Scheme": BALANCED}, "description": "Plano Equilibrado (necessário para o estacionamento de núcleos dos X3D de 2 CCDs)"})
    if not svc:
        problemas.append("driver de chipset AMD com o otimizador 3D V-Cache ausente")
    if gm == 0:
        problemas.append("Modo de Jogo desligado")
    if not problemas:
        return finding("CPU-02", "Processador", "ok", "X3D de 2 CCDs configurado como a AMD orienta", "Nada a fazer.", "—", "nenhuma", "consenso", {})
    return finding("CPU-02", "Processador", "alta", "Processador X3D de 2 CCDs fora da configuração recomendada pela AMD",
                   "Nesses processadores o jogo precisa rodar nos núcleos com cache extra; isso depende do plano Equilibrado, do driver de chipset e do Modo de Jogo.",
                   "Corrigir: " + "; ".join(problemas) + ".", "agente" if mud else "manual", "consenso",
                   {"cpu": c["cpu_name"], "plano": tipo, "servico_3dvcache": svc, "game_mode": gm}, mudancas=mud,
                   reverter="Restaurar a mudança de plano de energia.", manual="Driver de chipset: site oficial da AMD (amd.com/support → Chipsets).")


def r_chipset(inv, c):
    if c["cpu_vendor"] != "AMD" or c["notebook"] or g(inv, "cpu", "x3d_dois_ccds", default=False):
        return None
    ver = g(inv, "drivers_plataforma", "amd_chipset")
    if ver:
        return None
    if g(inv, "drivers_plataforma") is None:
        return None
    return finding("CPU-03", "Processador", "baixa", "Driver de chipset AMD não encontrado",
                   "Ele ajusta o gerenciamento de energia do processador. No PC de referência a atualização não mostrou ganho medido — é manutenção.",
                   "Instalar o 'AMD Chipset Software' do site oficial da AMD (o agente baixa e confere a assinatura; a instalação pede sua aprovação).",
                   "assistido", "medido", {}, confianca="media")


DDR_JEDEC_MAX = {"DDR4": 2666, "DDR5": 4800}
DDR_PLAUSIVEL = {"DDR4": (2133, 5333), "DDR5": (4000, 9600)}
# Velocidade de fábrica (com perfil) pelo código do pente — marcas comuns. Sem casar => desconhecida (não inventa).
RATED_PATTERNS = [
    (re.compile(r"^F[45]-(\d{4})"), 1),                 # G.Skill  F5-6000J3038F16G, F4-3600C16-8GVKC
    (re.compile(r"M\d[A-Z](\d{4})C\d"), 1),             # Corsair  CMK32GX5M2B6000C36, CMK16GX4M2E3200C16
    (re.compile(r"^KF[45](\d{2})C"), 100),              # Kingston Fury  KF560C40-16, KF432C16BB
    (re.compile(r"^KHX(\d{4})C"), 1),                   # Kingston HyperX  KHX3200C16D4
    (re.compile(r"^BL\d*K?\d+G(\d{2})C"), 100),         # Crucial Ballistix  BL2K16G36C16U4B
]


def rated_speed(part, tipo):
    p = (part or "").strip().upper()
    for rx, mult in RATED_PATTERNS:
        m = rx.search(p)
        if m:
            v = int(m.group(1)) * mult
            lo, hi = DDR_PLAUSIVEL.get(tipo, (0, 99999))
            return v if lo <= v <= hi else None
    return None


def r_xmp(inv, c):
    tipo = g(inv, "memoria", "tipo")
    mods = [m for m in as_list(g(inv, "memoria", "modulos")) if isinstance(m, dict)]
    if tipo not in DDR_JEDEC_MAX or not mods:
        return None
    conf = min((num(m.get("configurado_mts")) or 0) for m in mods)
    if not conf:
        return None
    rates = [r for r in (rated_speed(m.get("modelo"), tipo) for m in mods) if r]
    rated = min(rates) if rates else None
    perfil = "EXPO" if c["cpu_vendor"] == "AMD" else "XMP"
    dados = {"tipo": tipo, "configurado_mts": conf, "velocidade_de_fabrica_mts": rated, "modelos": [m.get("modelo") for m in mods]}
    if c["notebook"]:
        # Notebook: memória normalmente sem perfil ajustável na BIOS (revisão I3). Só informa quando o código do pente prova a diferença.
        if rated and conf < rated - 100:
            return finding("RAM-01", "Memória", "info", f"Memória a {conf:.0f} MT/s; o pente é de {rated} MT/s",
                           "Em notebook isso costuma ser limite do próprio notebook, sem opção na BIOS.", "Nada a fazer, salvo se o fabricante oferecer a opção.",
                           "nenhuma", "consenso", dados, confianca="media")
        return None
    if rated and conf < rated - 100:
        return finding("RAM-01", "Memória", "alta", f"Memória rodando a {conf:.0f} MT/s, mas o pente é de {rated} MT/s ({perfil} desligado)",
                       f"Ligar o {perfil} (o modo rápido da memória) faz o pente rodar na velocidade da caixa; o Siege depende bastante de memória. "
                       "No PC de referência a atualização de BIOS desligou o EXPO sem avisar.",
                       f"Ligar o perfil {perfil} na BIOS (1 opção).", "manual", "medido", dados,
                       manual="manuais/bios-<fabricante>.md (perfil de memória)", reverter=f"BIOS → perfil {perfil} = Auto/Desligado.",
                       validar="Diagnóstico de novo: velocidade configurada ≈ velocidade de fábrica.", confianca="alta")
    if rated:
        return finding("RAM-01", "Memória", "ok", f"Memória na velocidade de fábrica ({conf:.0f} MT/s)", "Nada a fazer.", "—", "nenhuma", "medido", dados)
    if conf <= DDR_JEDEC_MAX[tipo]:
        # Código do pente desconhecido: pode ser kit sem perfil (ex.: DDR4-2666 ou DDR5-4800 de fábrica). Não acusar como certo.
        return finding("RAM-01", "Memória", "media", f"Memória a {conf:.0f} MT/s — provavelmente sem o perfil {perfil}",
                       f"Se a caixa/etiqueta do pente diz uma velocidade maior, ligar o {perfil} na BIOS costuma dar FPS no Siege.",
                       f"Conferir a velocidade na etiqueta do pente (ou foto da caixa). Se for maior, ligar o {perfil} na BIOS.", "manual", "consenso", dados,
                       manual="manuais/bios-<fabricante>.md (perfil de memória)", reverter=f"BIOS → perfil {perfil} = Auto/Desligado.", confianca="media")
    return finding("RAM-01", "Memória", "ok", f"Memória a {conf:.0f} MT/s (perfil {perfil} provavelmente ligado)",
                   "Nada a fazer.", "—", "nenhuma", "consenso", dados)


def r_ram_channels(inv, c):
    n = g(inv, "memoria", "quantidade_modulos")
    ch = g(inv, "memoria", "canais_identificados")
    if not n:
        return None
    if n == 1:
        return finding("RAM-02", "Memória", "media" if c["notebook"] else "alta", "Só um pente de memória (um canal)",
                       "Com 1 pente a memória tem metade da 'largura'. Em jogos que dependem do processador, como o Siege, isso costuma custar bastante FPS.",
                       "Usar 2 pentes iguais (kit), nos slots indicados no manual da placa.", "compra", "consenso", {"modulos": n, "canais": ch}, confianca="alta")
    if n >= 2 and ch == 1 and not c["notebook"]:
        # Rótulos de slot variam por fabricante: com 2+ pentes, "1 canal" é só suspeita (revisão I4). Nunca mandar mexer sem conferir.
        return finding("RAM-02", "Memória", "baixa", "Os pentes podem estar no mesmo canal",
                       "Se os 2 pentes estiverem em slots do mesmo canal, a memória perde metade da 'largura'.",
                       "Conferir no manual da placa quais slots usar com 2 pentes (normalmente o 2º e o 4º a partir do processador). Só mexer se estiver diferente.",
                       "fisico", "hipotese", {"modulos": n, "canais": ch, "rotulos": g(inv, "memoria", "canais_rotulos")}, confianca="baixa")
    return None


def r_ram_total(inv, c):
    t = num(g(inv, "memoria", "total_gb"))
    if t and t < 15:
        return finding("RAM-03", "Memória", "media", f"Só {t:.0f} GB de memória",
                       "Com o jogo, o Discord e o navegador abertos, 8–12 GB enchem e o Windows passa a usar o disco: travadinhas.",
                       "Upgrade para 16 GB (2×8) ou 32 GB (2×16).", "compra", "consenso", {"total_gb": t})
    return None


def r_power(inv, c):
    tipo = g(inv, "energia", "plano_tipo")
    if tipo == "Economia de energia":
        return finding("ENE-01", "Windows", "alta", "Plano de energia em 'Economia de energia'",
                       "Ele segura o processador para gastar menos: perde FPS.",
                       "Trocar para 'Equilibrado' (o agente faz).", "agente", "oficial", {"plano": tipo},
                       mudancas=[{"type": "powerplan", "spec": {"Scheme": BALANCED}, "description": "Plano Equilibrado (sai do Economia de energia)"}],
                       reverter="Restaurar a mudança (volta o plano anterior).")
    return None


def r_laptop_power(inv, c):
    if not c["notebook"] or not g(inv, "equipamento", "bateria", "presente", default=False):
        return None
    if g(inv, "equipamento", "bateria", "na_tomada", default=True) is False:
        return finding("NOTE-01", "Notebook", "alta", "Notebook na bateria",
                       "Na bateria o notebook corta o desempenho da placa de vídeo e do processador.",
                       "Jogue (e meça) sempre na tomada, com o carregador original.", "fisico", "oficial", {})
    return None


def r_laptop_gpu_pref(inv, c):
    if not c["notebook"] or not c["dedicated"] or not c["integrated"]:
        return None
    prefs = {p.get("exe", "").lower(): p.get("valor", "") for p in as_list(g(inv, "jogo", "preferencia_gpu")) if isinstance(p, dict)}
    exes = set(prefs)
    for e in as_list(g(inv, "jogo", "executaveis")):   # inclui as cópias em "multiexe" (revisão)
        if isinstance(e, str) and e:
            exes.add(e.lower())
    for i in as_list(g(inv, "jogo", "instalacoes")):
        if isinstance(i, dict) and i.get("caminho"):
            exes.add((i["caminho"].rstrip("\\") + "\\RainbowSix.exe").lower())
    if not exes:
        return None
    missing = sorted(e for e in exes if "gpupreference=2" not in prefs.get(e, "").lower())
    if not missing:
        return finding("NOTE-02", "Notebook", "ok", "Siege configurado para usar a placa de vídeo dedicada", "Nada a fazer.", "—", "nenhuma", "oficial", {})
    mud = [{"type": "registry", "spec": {"Path": GPU_PREF_KEY, "Name": _orig_case(e, inv), "Kind": "String", "Value": "GpuPreference=2;"},
            "description": "Windows: usar a placa de vídeo dedicada (Alto desempenho) no Siege"} for e in missing]
    return finding("NOTE-02", "Notebook", "alta", "O Windows pode estar rodando o Siege no vídeo integrado",
                   "Em notebooks com 2 placas, o Windows escolhe qual usar por programa. No integrado o FPS despenca.",
                   "Marcar o Siege como 'Alto desempenho' (o agente faz; é a mesma opção de Configurações → Tela → Elementos gráficos).",
                   "agente", "oficial", {"exes": missing}, mudancas=mud, reverter="Restaurar as mudanças (volta como estava).")


def _orig_case(lower_path, inv):
    for p in as_list(g(inv, "jogo", "preferencia_gpu")):
        if isinstance(p, dict) and p.get("exe", "").lower() == lower_path:
            return p["exe"]
    for e in as_list(g(inv, "jogo", "executaveis")):
        if isinstance(e, str) and e.lower() == lower_path:
            return e
    for i in as_list(g(inv, "jogo", "instalacoes")):
        if isinstance(i, dict) and (i.get("caminho", "").rstrip("\\") + "\\RainbowSix.exe").lower() == lower_path:
            return i["caminho"].rstrip("\\") + "\\RainbowSix.exe"
    return lower_path


def r_game_mode(inv, c):
    if g(inv, "windows_jogos", "game_mode") == 0:
        return finding("WIN-01", "Windows", "baixa", "Modo de Jogo do Windows desligado",
                       "Ele prioriza o jogo e evita que o Windows Update instale coisas durante a partida.",
                       "Ligar (o agente faz).", "agente", "oficial", {"AutoGameModeEnabled": 0},
                       mudancas=[{"type": "registry", "spec": {"Path": "HKCU:\\Software\\Microsoft\\GameBar", "Name": "AutoGameModeEnabled", "Kind": "DWord", "Value": 1},
                                  "description": "Ligar o Modo de Jogo do Windows"}], reverter="Restaurar a mudança.")
    return None


def r_background_capture(inv, c):
    if g(inv, "windows_jogos", "captura_segundo_plano") == 1:
        return finding("WIN-02", "Windows", "media", "O Windows está gravando o jogo em segundo plano",
                       "A gravação contínua ('gravar o que aconteceu') usa a placa de vídeo o tempo todo. A Microsoft avisa que pode afetar o desempenho.",
                       "Desligar a gravação em segundo plano (o agente faz). Se você usa para clipes, mantenha.", "agente", "oficial",
                       {"HistoricalCaptureEnabled": 1},
                       mudancas=[{"type": "registry", "spec": {"Path": "HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\GameDVR", "Name": "HistoricalCaptureEnabled", "Kind": "DWord", "Value": 0},
                                  "description": "Desligar a gravação em segundo plano do Xbox Game Bar"}], reverter="Restaurar a mudança.")
    return None


def r_reboot(inv, c):
    if g(inv, "os", "reinicio_pendente") is True:
        return finding("WIN-03", "Windows", "baixa", "O Windows está esperando reiniciar", "Atualizações pela metade podem rodar no meio do jogo.",
                       "Reiniciar o PC antes de medir.", "fisico", "oficial", {})
    return None


def _game_volume(inv):
    inst = [i for i in as_list(g(inv, "jogo", "instalacoes")) if isinstance(i, dict)]
    if not inst:
        return None, None
    letter = inst[0].get("unidade")
    vol = next((v for v in as_list(g(inv, "armazenamento", "volumes")) if isinstance(v, dict) and v.get("letra") == letter), None)
    disk = None
    if vol:
        disk = next((d for d in as_list(g(inv, "armazenamento", "discos")) if isinstance(d, dict) and str(d.get("id")) == str(vol.get("disco"))), None)
    return vol, disk


def r_disk(inv, c):
    vol, disk = _game_volume(inv)
    out = []
    if disk and str(disk.get("tipo")).upper() == "HDD":
        out.append(finding("DISK-01", "Armazenamento", "media", "O Siege está instalado num HD (disco mecânico)",
                           "Carregamentos lentos e travadinhas quando o jogo lê arquivos.", "Mover o jogo para um SSD (a própria Steam/Ubisoft Connect move).",
                           "manual", "consenso", {"disco": disk.get("nome"), "unidade": vol.get("letra") if vol else None}))
    if vol and vol.get("gb"):
        free, total = num(vol.get("livre_gb")) or 0, num(vol.get("gb")) or 1
        if free < 20 or free / total < 0.08:
            out.append(finding("DISK-02", "Armazenamento", "baixa", f"Pouco espaço livre na unidade do jogo ({free:.0f} GB)",
                               "Com o disco quase cheio, atualizações do jogo falham e o Windows fica mais lento.", "Liberar espaço (pelo menos 30 GB).",
                               "manual", "consenso", {"livre_gb": free, "total_gb": total}))
    return out


def r_background_apps(inv, c):
    names = set(as_list(g(inv, "processos", "nomes"))) | {s.get("nome") for s in as_list(g(inv, "servicos_terceiros")) if isinstance(s, dict)}
    suites = sorted({v for k, v in BACKGROUND_SUITES.items() if k in names})
    out = []
    if suites:
        out.append(finding("BG-01", "Programas em segundo plano", "baixa", "Programas de RGB/periféricos rodando o tempo todo: " + ", ".join(suites),
                           "Se você não usa, eles só gastam processador e memória. No PC de referência, desligar 5 serviços da ASUS fez parte do pacote de +1,8%.",
                           "Diga quais você USA. Os que não usa o agente desativa (reversível; nada é desinstalado).", "agente", "medido",
                           {"programas": suites}, confianca="media"))
    ov = sorted({v for k, v in OVERLAY_TOOLS.items() if k in names})
    if ov:
        out.append(finding("BG-02", "Programas em segundo plano", "info", "Overlay de terceiros aberto: " + ", ".join(ov),
                           "Overlays desenham por cima do jogo. O BattlEye costuma tolerar, mas o agente nunca usa esse tipo de ferramenta. Feche-os durante o benchmark.",
                           "Fechar durante as medições.", "manual", "oficial", {"programas": ov}))
    return out


def r_bios_age(inv, c):
    m = num(g(inv, "placa", "bios_idade_meses"))
    if m is None or c["notebook"] or m < 18:
        return None
    return finding("BIOS-01", "Placa-mãe", "baixa", f"BIOS de {m:.0f} meses atrás",
                   "Versões novas trazem correções de estabilidade, segurança e memória. Ganho de FPS raramente é documentado.",
                   "Opcional: atualizar pelo método da própria BIOS. Fotografe todas as telas antes (só fotografar). Depois, religue o perfil de memória.",
                   "manual", "medido", {"bios": g(inv, "placa", "bios"), "data": g(inv, "placa", "bios_data")},
                   manual="manuais/bios-<fabricante>.md (atualizar a BIOS)", reverter="Normalmente não há volta para a versão anterior (avisar antes).",
                   confianca="media")


def r_tools(inv, c):
    f = g(inv, "ferramentas")
    if not isinstance(f, dict):
        return None
    falta = [n for n, ok in (("PresentMon", f.get("presentmon_ok")), ("Python", f.get("python")), ("permissão de medição", f.get("permissao_medicao"))) if not ok]
    if not falta:
        return None
    return finding("TOOL-01", "Preparação", "info", "Falta preparar: " + ", ".join(falta),
                   "Sem isso não dá para medir o FPS com precisão.", "Rodar a preparação (fase 0).", "agente", "oficial", {"faltando": falta})


def r_game_found(inv, c):
    if g(inv, "jogo") is None:
        return None
    if not as_list(g(inv, "jogo", "instalacoes")):
        return finding("GAME-00", "Jogo", "info", "Não encontrei o Rainbow Six Siege instalado",
                       "Procurei na Steam, no Ubisoft Connect e na lista de programas.", "Diga onde o jogo está instalado.", "manual", "oficial", {})
    if g(inv, "jogo", "configuracoes", "arquivo") is None:
        return finding("GAME-00", "Jogo", "info", "Arquivo de configurações do Siege não encontrado",
                       "Ele é criado quando o jogo abre pela primeira vez.", "Abra o jogo uma vez, feche, e rode o diagnóstico de novo.", "manual", "oficial", {})
    return None


# ------------------------------------------------------------------ regras que usam o benchmark

def r_bench(inv, c, bench):
    if not bench:
        return []
    out = []
    m = bench.get("metrics", {})
    gbr = m.get("gpu_busy_ratio")
    lim = ((bench.get("gpu") or {}).get("limitadores_pct") or {})
    thermal = max(lim.get("hw_thermal", 0) or 0, lim.get("sw_thermal", 0) or 0)
    if thermal > 5:
        out.append(finding("GPU-04", "Placa de vídeo", "media", f"Placa de vídeo reduzindo clock por temperatura ({thermal:.0f}% do tempo)",
                           "Calor demais faz a placa se proteger cortando desempenho.", "Limpar a poeira e melhorar a ventilação do gabinete.",
                           "fisico", "oficial", {"limitadores_pct": lim}))
    cap = detect_cap(bench)
    if cap:
        out.append(finding("CAP-01", "Medição", "alta", f"Parece haver um limite de FPS ativo (~{cap:.0f} FPS)",
                           "Com limite ligado, a medição bate no teto e esconde a diferença das otimizações.",
                           "Desligar temporariamente os limites (no jogo e no painel da placa de vídeo) e medir de novo.", "manual", "medido", {"fps_teto": cap}))
    if gbr is not None:
        if gbr >= 0.95:
            out.append(finding("LIM-01", "Gargalo", "info", f"O limite hoje é a placa de vídeo (ocupada {gbr:.0%} do tempo)",
                               "O resto do PC está entregando quadros mais rápido do que a placa de vídeo consegue desenhar.",
                               "Mais FPS daqui em diante vem de ajustes gráficos ou de uma placa mais forte.", "nenhuma", "medido", {"gpu_busy": gbr}))
        elif gbr <= 0.80 and not cap:
            out.append(finding("LIM-01", "Gargalo", "info", f"A placa de vídeo está sobrando (ocupada só {gbr:.0%} do tempo)",
                               "Quem limita é o processador/memória (ou um limite de FPS). Priorize os itens de Processador e Memória.",
                               "Ver os itens de processador e memória.", "nenhuma", "medido", {"gpu_busy": gbr}))
    return out


def detect_cap(bench):
    """Limite de FPS: mediana do frametime muito estável e P99 colado nela (variação mínima)."""
    m = bench.get("metrics", {})
    med, p99, fps = m.get("median_ms"), m.get("p99_ms"), m.get("avg_fps")
    if not med or not p99 or not fps:
        return None
    if p99 / med < 1.08 and (m.get("sd_ms") or 1) / med < 0.05:
        return 1000.0 / med
    return None


RULES = [r_tools, r_game_found, r_monitor_on_igpu, r_refresh, r_game_refresh, r_laptop_power, r_laptop_gpu_pref, r_boost, r_x3d_dual,
         r_xmp, r_ram_channels, r_ram_total, r_power, r_vsync, r_reflex, r_fps_limit, r_raw_input, r_nvidia_driver, r_other_gpu_driver,
         r_nvidia_panel, r_pcie, r_rebar, r_chipset, r_background_capture, r_game_mode, r_reboot, r_disk, r_background_apps,
         r_bios_age, r_security]


def evaluate(inv, bench=None):
    c = context(inv)
    out, errors = [], []
    for rule in RULES:
        try:
            r = rule(inv, c)
        except Exception as e:  # uma regra com defeito não pode derrubar o diagnóstico inteiro — mas fica registrada
            errors.append(f"{rule.__name__}: {type(e).__name__}: {e}")
            continue
        out.extend(r if isinstance(r, list) else ([r] if r else []))
    try:
        out.extend(r_bench(inv, c, bench))
    except Exception as e:
        errors.append(f"r_bench: {type(e).__name__}: {e}")
    out.sort(key=lambda f: (SEV_ORDER[f["severidade"]], f["id"]))
    return {"gerado": dt.datetime.now().isoformat(timespec="seconds"), "versao_regras": 1, "achados": out, "erros_regras": errors,
            "veredito": verdict(out, bench), "resumo_pc": pc_summary(inv, c)}


def verdict(findings, bench):
    """Responde 'estou perto do máximo?' com critério explícito."""
    pend = [f for f in findings if f["severidade"] in ("alta", "media") and f["quem_faz"] not in ("nenhuma", "compra")]
    altas = [f for f in pend if f["severidade"] == "alta"]
    if not bench:
        estado = "indefinido"
        texto = "Sem benchmark ainda: o veredito precisa de medição."
    elif altas:
        estado, texto = "nao", f"Ainda há {len(altas)} problema(s) importante(s) para resolver."
    elif pend:
        estado, texto = "quase", f"Perto do máximo; restam {len(pend)} ajuste(s) de impacto médio."
    else:
        estado, texto = "sim", "Sim: não sobrou ajuste de impacto relevante. Mais FPS agora depende de upgrade ou de baixar gráficos."
    return {"estado": estado, "texto": texto, "pendentes_alta": [f["id"] for f in altas], "pendentes_media": [f["id"] for f in pend if f["severidade"] == "media"]}


def pc_summary(inv, c):
    mods = [m for m in as_list(g(inv, "memoria", "modulos")) if isinstance(m, dict)]
    return {
        "tipo": "Notebook" if c["notebook"] else "Desktop",
        "cpu": c["cpu_name"], "gpu": c["main_gpu"].get("nome"),
        "ram": f"{g(inv, 'memoria', 'total_gb', default='?')} GB {g(inv, 'memoria', 'tipo', default='')} · {len(mods)} pente(s) · {min((num(m.get('configurado_mts')) or 0) for m in mods):.0f} MT/s" if mods else None,
        "placa": f"{g(inv, 'placa', 'fabricante', default='')} {g(inv, 'placa', 'modelo', default='')}".strip() or None,
        "bios": g(inv, "placa", "bios"), "monitor": f"{c['main_gpu'].get('resolucao') or '?'} @ {c['hz_now'] or '?'} Hz" if c["connected"] else None,
        "windows": f"{g(inv, 'os', 'nome', default='')} {g(inv, 'os', 'versao', default='')}".strip(),
    }


def board_vendor(inv):
    s = (g(inv, "placa", "fabricante", default="") or "").lower()
    for k in ("asus", "msi", "gigabyte", "asrock"):
        if k in s or (k == "msi" and "micro-star" in s):
            return k
    return "generico"


SEV_ICON = {"alta": "🔴", "media": "🟠", "baixa": "🟡", "info": "ℹ️", "ok": "✅"}


def to_markdown(res, inv):
    bv = board_vendor(inv)
    L = ["# Diagnóstico — FPS Agent", "", f"Gerado: {res['gerado']}", ""]
    s = res["resumo_pc"]
    L += ["## Seu PC", "", f"- **{s['tipo']}** · {s['cpu']} · {s['gpu']}", f"- Memória: {s['ram']}", f"- Placa: {s['placa']} (BIOS {s['bios']})",
          f"- Monitor: {s['monitor']}", f"- {s['windows']}", ""]
    L += ["## O que encontrei", "", "| | Item | Quem faz | Evidência |", "|---|---|---|---|"]
    for f in res["achados"]:
        if f["severidade"] == "ok":
            continue
        L.append(f"| {SEV_ICON[f['severidade']]} | **{f['titulo']}** — {f['porque']} | {f['quem_faz_texto']} | {f['evidencia']} |")
    oks = [f["titulo"] for f in res["achados"] if f["severidade"] == "ok"]
    if oks:
        L += ["", "**Já está certo:** " + " · ".join(oks)]
    L += ["", f"**Veredito:** {res['veredito']['texto']}"]
    if res["erros_regras"]:
        L += ["", "⚠ Regras com erro (diagnóstico parcial): " + "; ".join(res["erros_regras"])]
    return "\n".join(L).replace("bios-<fabricante>", f"bios-{bv}")


def main(argv=None):
    ap = argparse.ArgumentParser(description="Diagnóstico por regras a partir do inventário")
    ap.add_argument("inventory")
    ap.add_argument("--bench", help="summary.json de um benchmark (opcional)")
    ap.add_argument("--out", help="pasta de saída (padrão: pasta do inventário)")
    a = ap.parse_args(argv)
    with open(a.inventory, encoding="utf-8-sig") as f:
        inv = json.load(f)
    bench = None
    if a.bench:
        with open(a.bench, encoding="utf-8-sig") as f:
            bench = json.load(f)
    res = evaluate(inv, bench)
    res["inventario"] = os.path.abspath(a.inventory)
    res["fabricante_placa"] = board_vendor(inv)
    for fnd in res["achados"]:
        if fnd.get("manual"):
            fnd["manual"] = fnd["manual"].replace("bios-<fabricante>", f"bios-{res['fabricante_placa']}")
    out_dir = a.out or os.path.dirname(os.path.abspath(a.inventory))
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    jp, mp = os.path.join(out_dir, f"diagnostico-{stamp}.json"), os.path.join(out_dir, f"diagnostico-{stamp}.md")
    with open(jp, "w", encoding="utf-8") as f:
        json.dump(res, f, ensure_ascii=False, indent=2)
    with open(mp, "w", encoding="utf-8") as f:
        f.write(to_markdown(res, inv))
    print(f"Diagnóstico: {jp}\nResumo:      {mp}")
    n = {k: sum(1 for x in res["achados"] if x["severidade"] == k) for k in SEV_ORDER}
    print(f"Achados: {n['alta']} alta · {n['media']} média · {n['baixa']} baixa · {n['info']} info · {n['ok']} ok · veredito: {res['veredito']['estado']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
