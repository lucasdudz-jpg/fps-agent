Fonte(s): https://www.nvidia.com/en-us/software/nvidia-app/ · https://www.nvidia.com/en-us/geforce/news/nvidia-app-download-and-features/ · https://www.nvidia.com/content/Control-Panel-Help/vLatest/en-us/mergedProjects/nv3d/Manage_3D_Settings_(reference).htm · https://www.nvidia.com/en-us/geforce/news/nvidia-app-update-5-geforce-game-ready-driver/ · Revisado em: 2026-11-28 · Validado em PC real: não

# NVIDIA — NVIDIA App e Painel de Controle NVIDIA

Placa de vídeo: **{MODELO_GPU}** · Driver atual: **{VERSAO_DRIVER_ATUAL}** · Driver novo: **{VERSAO_DRIVER_NOVA}** · Monitor: **{TAXA_MONITOR} Hz**

**Regras para todas as seções**
- Faça **com o jogo fechado** (e o Ubisoft Connect/Steam fechados). Nunca mude nada durante uma partida.
- Estas mudanças são **manuais**: você clica; o agente só orienta e anota o valor **antes** e **depois** (em `data/manual-changes.md`).
- 📸 Antes de mudar qualquer item, **tire uma foto** da tela como está.
- O agente **nunca** usa o **nvidiaProfileInspector** com o jogo aberto (e só usa com sua aprovação, com tudo fechado).
- Os nomes podem aparecer em português ou inglês, e mudar um pouco entre versões do app. Se não achar, avise o agente.

Onde ficam:
- **NVIDIA App**: menu Iniciar → digite "NVIDIA App".
- **Painel de Controle NVIDIA**: clique direito na área de trabalho → **Mostrar mais opções** → **Painel de Controle NVIDIA** (ou menu Iniciar → "Painel de Controle NVIDIA").

---

## 1. Atualizar o driver de vídeo
Objetivo: instalar o driver {VERSAO_DRIVER_NOVA}, que traz correções e otimizações para jogos.

1. Abra o **NVIDIA App** → aba **Drivers** (no topo/lateral).
2. Se aparecer uma versão nova, clique **Baixar** (Download).
3. Quando terminar, escolha **Instalação expressa** (Express Installation).
4. Espere; a tela pode piscar ou ficar preta por alguns segundos. É normal.
5. Reinicie o PC se pedir.

⚠️ Cuidados: não use sites de "atualizador de drivers". Só o NVIDIA App ou nvidia.com. A instalação expressa **mantém** suas configurações.
↩️ Como desfazer: na mesma aba **Drivers**, role para baixo e use a opção de **reverter / instalar versão anterior** (se disponível), ou baixe a versão {VERSAO_DRIVER_ATUAL} em nvidia.com.

## 2. Limite de FPS global (Taxa máxima de quadros / Max Frame Rate)
Objetivo: o limite trava o FPS num número; para o teste de desempenho ele precisa estar **desligado**, senão a medição fica "presa" no limite.

Valor atual detectado: **{LIMITE_FPS_ATUAL}** — anote antes de mudar.

**Desligar para o teste**
1. NVIDIA App → **Gráficos** (Graphics) → **Configurações globais** (Global Settings).
2. Ache **Taxa máxima de quadros** (Max Frame Rate).
3. Coloque **Desligado** (Off).
4. Veja também em **Configurações do programa** → Rainbow Six Siege: se houver limite ali, desligue também (o do programa vence o global).

**Religar depois do teste**
1. Mesmo lugar → **Ligado** (On) → coloque de volta **{LIMITE_FPS_ATUAL}**.

⚠️ Cuidados: o limite do próprio jogo também conta. O agente avisa qual usar.
↩️ Como desfazer: volte ao valor anotado ({LIMITE_FPS_ATUAL}).

## 3. Cache de sombreador (Shader Cache Size)
Objetivo: o cache guarda os "desenhos" já preparados do jogo; com ele, o jogo não trava (stutter) ao ver algo pela primeira vez.

1. NVIDIA App → **Gráficos** → **Configurações globais**.
2. **Tamanho do cache de sombreador** (Shader Cache Size) → **Padrão do driver** (Driver Default).

⚠️ Cuidados: **nunca** coloque **Desativado** (Disabled) — causa travadinhas no jogo.
↩️ Como desfazer: voltar para **Padrão do driver**.

## 4. RTX Dynamic Vibrance (cor reforçada por IA)
Objetivo: deixar as cores mais vivas. É só visual; usa a placa de vídeo, então **pode custar alguns FPS** — o agente mede.

1. NVIDIA App → **Gráficos** → **Configurações globais** ou **Configurações do programa** → Rainbow Six Siege (pode variar conforme a versão do app).
2. Ache **RTX Dynamic Vibrance** → **Ligado** ou **Desligado**.
3. Em algumas versões também aparece no **painel do jogo (Alt+Z) → Filtros de jogo**.

⚠️ Cuidados: o Alt+Z abre o painel **da própria NVIDIA**; mesmo assim, **não use com partida rolando**. Prefira a opção da seção 7 (custo zero).
↩️ Como desfazer: **Desligado**.

## 5. Modo de baixa latência (Low Latency Mode)
Objetivo: diminuir o atraso entre clique e tela. No Siege, o **NVIDIA Reflex do jogo** faz isso melhor e **substitui** esta opção.

1. Dentro do jogo (menu de opções de vídeo): **NVIDIA Reflex** → **Ativado** ou **Ativado + Boost**. Qual é melhor muda de PC para PC: o agente testa os dois no benchmark e fica com o que medir melhor.
2. Painel/App NVIDIA → **Modo de baixa latência**: deixe em **Desligado** (padrão). Com Reflex ligado ele é ignorado.

⚠️ Cuidados: ligar "Ultra" aqui junto com Reflex não ajuda e confunde a medição.
↩️ Como desfazer: voltar ao valor anotado.

## 6. Modo de gerenciamento de energia (Power management mode)
Objetivo: dizer à placa de vídeo para não "economizar" durante o jogo. Ganho costuma ser pequeno — o agente mede antes de manter.

1. NVIDIA App → **Gráficos** → **Configurações do programa** → Rainbow Six Siege (melhor por jogo do que global).
2. **Modo de gerenciamento de energia** → **Preferir desempenho máximo** (Prefer maximum performance).

⚠️ Cuidados: no **global** isso deixa a placa mais quente e gastando mais energia o tempo todo. Prefira só no jogo.
↩️ Como desfazer: voltar para **Normal** (padrão).

## 7. Vibração digital (Digital Vibrance) — cores vivas com custo zero
Objetivo: cores mais fortes sem perder FPS (é um ajuste de cor da tela, não do jogo).

1. Abra o **Painel de Controle NVIDIA**.
2. **Tela → Ajustar configurações de cor da área de trabalho**.
3. Escolha o monitor → marque **Usar configurações NVIDIA**.
4. **Vibração digital**: mova a barra (padrão **50%**; o agente sugere um valor, ex. 60–70%).
5. **Aplicar**.

⚠️ Cuidados: muda as cores de tudo (Windows, vídeos), não só do jogo.
↩️ Como desfazer: **Vibração digital** → **50%** → Aplicar.

## 8. Faixa de cor "Completa" (Full) — sem impacto em FPS
Objetivo: evitar imagem "lavada" (cinza no lugar do preto), principalmente em cabo HDMI.

**Para jogos e Windows** (o que mais importa):
1. Painel de Controle NVIDIA → **Tela → Alterar resolução**.
2. No item 3, marque **Usar configurações de cor NVIDIA**.
3. **Faixa dinâmica de saída** → **Completa** (Full) → Aplicar.

**Para vídeos** (players de vídeo):
1. Painel de Controle NVIDIA → **Vídeo → Ajustar configurações de cor do vídeo**.
2. **Com as configurações NVIDIA** → aba **Avançado** → **Faixa dinâmica** → **Completa (0-255)** → Aplicar.

⚠️ Cuidados: alguns monitores/TVs têm uma opção parecida no menu do próprio monitor ("Black level", "HDMI range"). Se depois disso o preto ficar "esmagado" (sem detalhe nas sombras), volte.
↩️ Como desfazer: voltar para **Usar configurações padrão** / **Limitada** e Aplicar.
