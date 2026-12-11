# Rainbow Six Siege X (PC) — base de conhecimento

Revisado em 2026-11-28. Convenção: **[validado]** = conferido num PC real neste projeto; **[fonte]** = documentação; **[hipótese]**
= medir antes de afirmar. Guias de "melhores configurações" da internet são em geral opinião/SEO, sem medição: tratados como fracos.
A Ubisoft não documenta o significado dos números do `GameSettings.ini`; só o que está marcado [validado] é confiável.

## Arquivos e caminhos
- Configurações: `Documentos\My Games\Rainbow Six - Siege\<id do perfil>\GameSettings.ini` (usar a pasta Documentos real — pode
  estar no OneDrive). Com vários perfis, vale o modificado mais recentemente. [validado]
- O jogo grava o `.ini` ao fechar e ao salvar opções no menu: **alterar o arquivo só com o jogo fechado**, senão é sobrescrito. [validado]
- Instalação: Steam (app 359550, `libraryfolders.vdf` + `appmanifest_359550.acf`) ou Ubisoft Connect (registro
  `HKLM\SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs\635`). Também há cópias do executável em `multiexe\` e em
  `%LOCALAPPDATA%\ubisoft\r6s\multiexe\` — preferências de GPU por app devem cobrir todas. [validado]
- Benchmark embutido: Opções → Gráficos → **Executar benchmark**. Resultado em `Documentos\My Games\Rainbow Six - Siege\Benchmark\Benchmark-*.ini`
  (Fps, LowestFps, HighestFps, RawFrameTimes ≈ 77 s, LoadingTime ≈ 3,5 s) — só média/mín/máx, sem 1% low: por isso o PresentMon. [validado]

## Chaves do `GameSettings.ini`
| Chave | Significado | Confiança |
|---|---|---|
| `DISPLAY.NVReflex` | 0 = Desligado · 1 = Ativado · 2 = Ativado + Boost | [validado] |
| `INPUT.RawInputMouseKeyboard` | 0 = desligado · 1 = ligado | [validado] |
| `DISPLAY_SETTINGS.VSync` | 0 = desligado | [validado] |
| `DISPLAY.FPSLimit` | 0 = sem limite; >0 = limite (provável valor em FPS) | 0 [validado]; valor [hipótese] |
| `DISPLAY_SETTINGS.WindowMode` | 0 = Tela cheia | [validado]; outros valores [hipótese] (provável 1 janela, 2 sem bordas) |
| `DISPLAY_SETTINGS.RefreshRate` | taxa exata do monitor (ex.: 239.757004) | [validado] |
| `DISPLAY_SETTINGS.ResolutionWidth/Height` | resolução | [validado] |
| `CUSTOM_QUALITY.RenderScalingFactor`, `Texture`, `TextureFiltering`, `Shadow`, `AntiAliasing`, `Upscaler`, `TextureVRAMLimit`, `Atmospheric` | números sem mapeamento oficial | **ler no menu do jogo** — não deduzir |
| `DISPLAY.NVReflexIndicator` | indicador de latência do Reflex na tela | [hipótese] |

## Fatos medidos (PC de referência: Ryzen 7 7800X3D + RTX 4070, 1080p 240 Hz, Windows 11 24H2)
- **API:** só DirectX 12 no Siege X (Vulkan e DX11 removidos). [fonte: imprensa; datas exatas não confirmadas na Ubisoft]
- **Modo de exibição** em tela cheia: "Hardware Composed: Independent Flip", com tearing permitido, 0% de quadros descartados —
  o caminho mais rápido. "Desativar otimizações de tela cheia" e "executar como admin" não mudam nada. [validado]
- **Reflex Ativado + Boost:** −1,6% de FPS (p = 0,003) versus Ativado, sem ganho de latência mensurável. [validado em 1 PC —
  **não generalizar**: em outro hardware o Boost pode empatar ou ganhar; recomendar só depois de teste A/B no PC do usuário]
- **PC Latency (Reflex):** o Siege não expõe esses marcadores para o PresentMon (`--track_pc_latency` sem dados). Latência
  total não é medível por software aqui. [validado]
- **Benchmark:** ~3,5 s de carregamento com um quadro de transição de 64–168 ms, depois ~71 s renderizando. Rodadas alinhadas
  nesse pico variam < 1% no FPS médio → 2 rodadas por configuração bastam. [validado]
- **GPU-bound a 1080p** com RTX 4070 nos gráficos competitivos: GPU ocupada 98–99% do tempo. [validado] Em PCs com GPU mais
  forte (ou CPU mais fraca) o limite tende a ser o processador/memória. [hipótese — o diagnóstico mede]
- **MsCPUBusy do PresentMon com Reflex ligado inclui a espera do Reflex** → não usar como medida da carga real da CPU. [validado]

## Opções do jogo — orientação (visibilidade primeiro)
- **Reflex:** ligado (NVIDIA). "Ativado" x "Ativado + Boost": decidir por teste A/B no PC do usuário, nunca pelo PC de
  referência. [fonte NVIDIA; modo = hipótese até medir]
- **V-Sync:** sem G-SYNC/FreeSync, desligado (menor atraso). Com G-SYNC/FreeSync ligado, V-Sync + Reflex é recomendado pela
  NVIDIA (e pela Valve no CS2): sem cortes, o Reflex limita um pouco abaixo da taxa do monitor (~225 em 240 Hz). Desligado dá
  um pouco menos de atraso com cortes. É escolha do jogador — pergunte se o G-SYNC está ligado antes de propor. [fonte]
- **Raw Input:** ligado (mira sem processamento do Windows). [consenso]
- **Taxa de atualização do jogo** = a do monitor. [fonte]
- **Escala de renderização 100%**, sem upscaler a 1080p para competitivo (clareza). Não reduzir para ganhar FPS (regra do produto).
- **Sombras:** não zerar sem testar — sombras de jogadores podem dar informação. Comportamento por nível no Siege X: [hipótese].
- **Filtragem de textura / qualidade de textura:** custo baixo se couber na VRAM; nitidez à distância. [hipótese — medir]
- **FOV:** escolha pessoal (90 é o mais comum entre pros; popularidade não é prova).

## Anti-cheat e requisitos (ver `skills/otimizar/references/seguranca.md`)
BattlEye + R6 ShieldGuard. Ranqueada (Legend Division): Secure Boot + TPM 2.0 + Integridade de Memória (HVCI), admin temporário
para a checagem e 2FA por aplicativo (Ubisoft, Operation Split Fire). Desde o Y11 a Ubisoft detecta macros e manipulação de entrada.

## Pendências de conhecimento (medir quando possível)
1. Mapear `RenderScalingFactor`, `Texture*`, `Shadow`, `AntiAliasing` mudando um a um no menu e comparando o `.ini`.
2. `WindowMode` 0 vs sem bordas: atraso e frametime.
3. Efeito de sombras/texturas no FPS em GPUs de entrada (GTX 1650/RTX 3050).
4. Comportamento em GPUs AMD/Intel (Anti-Lag 2 no Siege? FSR?).
