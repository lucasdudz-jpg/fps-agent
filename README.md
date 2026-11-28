# FPS Agent — mais FPS no Rainbow Six Siege, sem arriscar sua conta

Um especialista que roda dentro do **Claude Code** e deixa o seu PC rendendo o máximo que o hardware permite no Siege X:

1. **Diagnóstico completo:** processador, placa de vídeo, memória, monitor, Windows, BIOS, configurações do jogo.
2. **Mede o FPS de verdade**, com o benchmark do próprio jogo: FPS médio, 1% low e travadinhas.
3. **Corrige o que vale a pena**, sempre com a sua aprovação. O que dá para automatizar, ele faz; o resto (BIOS, por exemplo) vem
   como manual simples, feito para o seu modelo de placa.
4. **Mede de novo** e mostra, num relatório visual, quanto ganhou e se o PC está perto do máximo.

Tudo é **reversível** e nada encosta no jogo ou no anti-cheat. Ele **nunca** desliga as proteções que a ranqueada exige (Secure
Boot, TPM, Integridade de Memória).

## O que você precisa
- Windows 10 ou 11, com o Rainbow Six Siege X instalado (Steam ou Ubisoft Connect).
- [Claude Code](https://claude.com/claude-code) instalado (terminal, app desktop ou VS Code) e uma conta Claude.
- [Git para Windows](https://git-scm.com/download/win) (o Claude Code usa para baixar o plugin).
- O resto o próprio FPS Agent instala na primeira vez, sempre pedindo permissão: o Python e o medidor de FPS da Intel (PresentMon).

## Instalar (2 minutos)
No Claude Code, digite um comando de cada vez:
```
/plugin marketplace add lucasdudz-jpg/fps-agent
/plugin install fps-agent@fps-agent
```
Depois feche e abra o Claude Code de novo.

## Usar
Digite:
```
/fps-agent:otimizar
```
ou só escreva algo como **"quero mais FPS no Siege"**. O agente guia o resto, passo a passo.

Outros comandos:
- `/fps-agent:medir`: só mede o FPS, sem mudar nada. Bom depois de trocar uma peça ou um driver.
- `/fps-agent:desfazer`: mostra o que foi alterado e desfaz tudo ou parte.

**O que você vai fazer:**
- aprovar as mudanças;
- clicar em **Sim** quando o Windows pedir permissão;
- clicar em **Executar benchmark** no jogo quando ouvir o bipe;
- fazer o que for físico ou dentro da BIOS, com manual.

O resto é com o agente.

## Atualizar
```
claude plugin marketplace update fps-agent
claude plugin update fps-agent@fps-agent
```

## Desinstalar
1. Antes, se quiser voltar tudo como era: `/fps-agent:desfazer`.
2. Depois: `/plugin uninstall fps-agent@fps-agent`.

O histórico de mudanças fica em `%LOCALAPPDATA%\FPSAgent`, para dar para desfazer mesmo depois de atualizar o plugin. Pode apagar
essa pasta quando não precisar mais.

## Segurança e privacidade
- Com o jogo aberto, o agente **só mede**. Ele usa o PresentMon (eventos do próprio Windows, fora do jogo, sem desenhar nada na
  tela), o nvidia-smi e os contadores do Windows. Não existe declaração oficial da Ubisoft/BattlEye sobre medidores de FPS: o risco
  é considerado baixo, **não zero**.
- Toda mudança faz backup antes, é conferida depois e fica registrada. Sem "otimizadores milagrosos", debloat ou tweaks de registro
  sem evidência.
- Nada é enviado para a internet pelo FPS Agent. Os dados do diagnóstico ficam no seu PC. A conversa com o Claude segue as regras
  da sua conta Claude.

## Status desta versão (0.1.0, beta)
- **Validado num PC real:** Ryzen 7800X3D + RTX 4070, placa ASUS AM5, Windows 11 em inglês. Lá o diagnóstico, o benchmark, a
  análise, as mudanças e a reversão foram testados de ponta a ponta.
- **Testado só com PCs simulados**, ainda não em máquina real: Intel, placas de vídeo AMD/Intel, notebooks, Windows em português,
  placas MSI/Gigabyte/ASRock. Se encontrar algo estranho, conte para quem te passou o plugin.

Detalhes técnicos: [docs/ARQUITETURA.md](docs/ARQUITETURA.md) · [docs/VALIDACAO.md](docs/VALIDACAO.md) · [docs/DECISIONS.md](docs/DECISIONS.md)

Licença MIT. O FPS Agent não tem relação com a Ubisoft, a BattlEye, a NVIDIA, a AMD ou a Intel.
