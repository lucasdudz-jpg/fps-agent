Fonte(s): https://www.amd.com/en/resources/support-articles/faqs/DH3-033.html · https://www.amd.com/en/resources/support-articles/faqs/DH3-012.html · https://www.amd.com/en/products/software/adrenalin/radeon-software-anti-lag.html · https://www.intel.com/content/www/us/en/support/articles/000100501.html · https://www.intel.com/content/www/us/en/support/articles/000090831.html · Revisado em: 2026-11-28 · Validado em PC real: não

# Placa de vídeo AMD Radeon e Intel Arc — básico

> ⚠️ **Não validado em PC real.** Os nomes de menu mudam bastante entre versões. Se não achar um item, **não procure "parecido"** — avise o agente.

Placa de vídeo: **{MODELO_GPU}** · Driver atual: **{VERSAO_DRIVER_ATUAL}** · Driver novo: **{VERSAO_DRIVER_NOVA}**

**Regras**
- Faça **com o jogo fechado**. Nunca mude nada durante uma partida.
- Mudanças são **manuais**: você clica; o agente anota o valor antes e depois (em `data/manual-changes.md`).
- 📸 Tire foto da tela antes de mudar.
- **NVIDIA Reflex não existe em placas AMD/Intel.** No jogo, a opção do Reflex fica indisponível; use o recurso do driver (abaixo).

---

## AMD — AMD Software: Adrenalin Edition
Onde fica: clique direito na área de trabalho → **AMD Software: Adrenalin Edition** (ou menu Iniciar → "AMD Software").

### A1. Atualizar o driver
Objetivo: instalar o driver {VERSAO_DRIVER_NOVA}, com correções para jogos.
1. Abra o AMD Software → aba **Drivers e software** (Driver & Software).
2. Clique **Verificar atualizações**.
3. Prefira a versão **Recomendada** (a "Opcional" é mais nova e menos testada) — o agente indica.
4. **Baixar** → **Instalar**. A tela pode piscar. Reinicie se pedir.

⚠️ Cuidados: baixe só pelo AMD Software ou amd.com. Não marque "Redefinição de fábrica" sem o agente pedir (apaga suas configurações).
↩️ Como desfazer: instale a versão anterior {VERSAO_DRIVER_ATUAL} baixada de amd.com.

### A2. Radeon Anti-Lag (no lugar do Reflex)
Objetivo: reduzir o atraso entre clique e tela.
1. AMD Software → **Jogos** (Gaming) → **Gráficos** (Graphics) → **Gráficos globais** ou o perfil do Rainbow Six Siege.
2. **Radeon Anti-Lag** → **Ligado**.

⚠️ Cuidados: a AMD avisa que **Anti-Lag e Radeon Chill não ligam juntos** — ligar um desliga o outro.
↩️ Como desfazer: **Radeon Anti-Lag** → **Desligado**.

### A3. Limitadores de FPS — desligar para o teste
Objetivo: limitadores "prendem" o FPS e estragam a medição. Desligue antes do teste e volte depois.
1. AMD Software → **Jogos → Gráficos** (global e perfil do Siege).
2. **Radeon Chill** → **Desligado** (anote os valores mín./máx. antes).
3. **Frame Rate Target Control (FRTC)**, se existir na sua versão (às vezes em **Avançado**) → **Desligado**.
4. Depois do teste: volte aos valores anotados.

⚠️ Cuidados: o limite do próprio jogo também conta. O agente avisa qual usar.
↩️ Como desfazer: religar com os valores anotados.

### A4. Cache de shader
Objetivo: o cache guarda os "desenhos" já preparados do jogo e evita travadinhas.
1. AMD Software → **Jogos → Gráficos → Avançado**.
2. Se houver opção de **Shader Cache**, deixe **ligado / Otimizado pela AMD**.
3. Não use **Redefinir cache de shader** sem o agente pedir (o jogo trava mais até refazer o cache).

↩️ Como desfazer: voltar para **ligado / Otimizado pela AMD**.

### A5. Smart Access Memory
É o mesmo que **Resizable BAR**: liga na BIOS (veja o manual da sua placa-mãe, seção 4). No AMD Software pode aparecer em **Desempenho → Ajuste** só como informação.

---

## Intel Arc — Intel Graphics Software (substituiu o Arc Control)
Onde fica: menu Iniciar → **Intel Graphics Software** (placas/drivers antigos: **Intel Arc Control**). A Intel informa que só o Intel Graphics Software recebe novidades.

### I1. Atualizar o driver
Objetivo: instalar o driver {VERSAO_DRIVER_NOVA}, com correções para jogos.
1. Abra o Intel Graphics Software e procure a área de **driver / atualizações** (pode variar conforme a versão).
2. Ou use o **Intel Driver & Support Assistant** do site intel.com.
3. Baixe → instale → reinicie se pedir.

⚠️ Cuidados: placas Intel Arc **precisam de Resizable BAR ligado** na BIOS para render bem (veja o manual da placa-mãe, seção 4).
↩️ Como desfazer: instale a versão anterior {VERSAO_DRIVER_ATUAL} baixada de intel.com.

### I2. Limitador de FPS — desligar para o teste
Objetivo: o limitador "prende" o FPS e estraga a medição.
1. Intel Graphics Software → área de **Gráficos** (global ou por jogo).
2. Procure **Limitador de taxa de quadros** (Frame Rate Limiter) — pode variar ou não existir na sua versão.
3. Anote o valor → **Desligado** para o teste → volte ao valor depois.

↩️ Como desfazer: religar com o valor anotado.

### I3. Baixa latência
Se aparecer **Modo de baixa latência** (Low Latency), o agente decide se liga — teste com medição antes de manter.
