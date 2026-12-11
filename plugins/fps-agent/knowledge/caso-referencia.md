# Caso de referência — o primeiro PC otimizado (nov/2026)

Use como exemplo do processo e das armadilhas, **não como receita**: outro PC tem outros problemas. Dados anonimizados.

**PC:** Ryzen 7 7800X3D · RTX 4070 · 2×16 GB DDR5-6000 · placa-mãe ASUS X670E (AM5) · monitor 1080p 240 Hz (DisplayPort) ·
Windows 11 24H2 · Siege pela Steam · gráficos já em competitivo, tela cheia, V-Sync off, Reflex on.

## O que foi feito e o resultado
| # | Mudança | Resultado | Lição |
|---|---|---|---|
| 1 | BIOS de 2024 → 2026 (pela própria BIOS, EZ Flash; o app da fabricante não oferecia a BIOS) | atualizada | Fotografe tudo antes; **o flash zera os ajustes** |
| 2 | Achado: **Core Performance Boost estava desligado** (CPU presa em 4,2 GHz) → ligado (~4,75 GHz) | não medido antes/depois | Verificar boost sob carga (CPU-01) pega isso |
| 3 | EXPO tinha caído para 4800 após o flash → religado (6000) | — | RAM-01 depois de qualquer BIOS |
| 4 | Driver de chipset AMD 6.06 → 8.09 | sem efeito medido | Manutenção, não ganho |
| 5 | Benchmark inicial (benchmark do jogo, alinhado) | ~388 FPS · 1% low ~271 · 0,1% low ~194 · GPU 98–99% | Limite = placa de vídeo |
| 6 | Reflex Ativado → Ativado + Boost | **−1,6% FPS** (real) → **revertido** | "Opção de desempenho" pode piorar *neste* PC; em outro, testar A/B antes de recomendar |
| 7 | Pacote junto: driver NVIDIA 610 → 621, RTX Dynamic Vibrance off (estava ligado), Shader Cache Desativado → Padrão, 5 serviços ASUS desativados | **+1,8% FPS** (390 → 397, p = 0,003); 1% low igual | Ajustes escondidos existem; "tudo junto" impede atribuir |
| 8 | Raw Input ligado | não muda FPS | Consistência de mira |

**Saldo:** +1,8% de FPS medido, mesmas quedas, BIOS/drivers em dia, boost recuperado. O PC já estava perto do máximo da GPU.
Para mais FPS: placa de vídeo mais forte — mas só depois de medir o teto do processador.

## Armadilhas que custaram tempo (já resolvidas no produto)
- Ferramenta de GPU (nvidia-smi em loop) perdia os dados ao ser encerrada → coletor 1 consulta/s gravada na hora.
- Captura vazia marcada como "ok" → agora é erro.
- Clique no benchmark fora da janela de gravação → "pioras" falsas → alinhamento automático no início do benchmark.
- Afirmação errada "CPU e GPU quase empatados" (o dado incluía a espera do Reflex) → corrigida e documentada.
- Um serviço da fabricante da placa-mãe **religou sozinho** (tarefas agendadas do app reativam). Desativar serviço não é
  definitivo com esses apps instalados: verificar depois do reinício; a solução definitiva é o usuário desinstalar o app que não usa.
- Scripts PowerShell sem BOM quebram acentos no Windows PowerShell 5.1 → todos os scripts têm BOM (teste automático).
- Windows cria no máximo **1 ponto de restauração por 24 h**.
- O usuário não quer passos manuais nem textos longos: instruções curtas, o agente executa, o usuário só aprova.
