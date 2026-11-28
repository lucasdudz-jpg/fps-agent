Fonte(s): https://support.microsoft.com/en-us/windows/change-your-screen-refresh-rate-c8ea729e-0678-015c-c415-f806f04aae5a · https://support.microsoft.com/topic/0d6a2b6b-2e87-4611-9980-ac9ea2175734 · https://support.microsoft.com/en-us/topic/3f006843-2c7e-4ed0-9a5e-f9389e535952 · https://devblogs.microsoft.com/directx/navigating-the-redesigned-graphics-settings-page · Revisado em: 2026-11-28 · Validado em PC real: não

# Windows 11 — ajustes simples

Monitor: **{MODELO_MONITOR}** · Taxa máxima: **{TAXA_MAXIMA_MONITOR} Hz** · Taxa atual: **{TAXA_ATUAL} Hz** · Placa de vídeo: **{MODELO_GPU}**

Faça tudo **com o jogo fechado**. Os nomes podem mudar um pouco entre versões do Windows.

---

## 1. Taxa de atualização do monitor
Objetivo: fazer o monitor mostrar todas as imagens que ele consegue ({TAXA_MAXIMA_MONITOR} Hz). Se estiver em 60 Hz, você vê menos quadros do que o PC gera.

1. Aperte **Windows + I** (abre as Configurações).
2. **Sistema → Tela**.
3. Role e clique **Tela avançada**.
4. Se tiver mais de um monitor, escolha o do jogo no topo.
5. Em **Escolher uma taxa de atualização**, selecione **{TAXA_MAXIMA_MONITOR} Hz**.
6. Se aparecer "Manter alterações?", clique **Manter**.

Se o valor máximo não aparecer: veja a seção 2 (cabo/porta) e use o cabo que veio com o monitor (**DisplayPort** costuma liberar a taxa máxima).
⚠️ Cuidados: taxas com **asterisco (\*)** mudam a resolução — evite. No jogo, deixe a mesma taxa nas opções de vídeo.
↩️ Como desfazer: volte em **Escolher uma taxa de atualização** e selecione **{TAXA_ATUAL} Hz**. Se a tela ficar preta, espere 15 segundos: o Windows volta sozinho.

## 2. Cabo do monitor na placa de vídeo (não na placa-mãe)
Objetivo: usar a placa de vídeo de verdade. Com o cabo na placa-mãe, o jogo pode rodar no vídeo fraco do processador e perder muito FPS.

Como reconhecer, olhando a **traseira do gabinete**:
- **Saídas da placa de vídeo** ✅: ficam **mais embaixo**, numa fileira **deitada** (horizontal), numa chapinha separada, longe das USB.
- **Saídas da placa-mãe** ❌: ficam **mais em cima**, no painel **em pé** junto das **USB**, rede e som.

Passos (físico):
1. **Desligue o PC** pelo Windows e tire da tomada.
2. Tire o cabo do monitor da saída de cima (placa-mãe), se estiver lá.
3. Ligue na saída de baixo (placa de vídeo) — **DisplayPort** de preferência.
4. Ligue o PC de novo. Depois, refaça a seção 1.

⚠️ Cuidados: não force o conector. Algumas saídas da placa-mãe vêm com tampinha plástica — deixe.
↩️ Como desfazer: com o PC desligado, volte o cabo para onde estava.

## 3. Escolher a placa de vídeo forte para o jogo (notebooks)
Objetivo: em notebook com dois vídeos, garantir que o Siege use o vídeo dedicado (o forte), e não o integrado.

1. **Windows + I → Sistema → Tela → Elementos gráficos**.
2. Clique **Adicionar aplicativo da área de trabalho** (ou **Procurar**) e escolha **RainbowSix.exe** em {CAMINHO_EXE_JOGO}.
3. Clique no app na lista → **Opções**.
4. Marque **Alto desempenho** (deve mostrar {MODELO_GPU}) → **Salvar**.

⚠️ Cuidados: só aponte o arquivo, com o jogo fechado. Em desktop com uma placa só, isso não muda nada.
↩️ Como desfazer: mesmo lugar → **Opções → Deixar o Windows decidir** → Salvar (ou **Remover** o app da lista).

## 4. Notebook na tomada + modo "Melhor desempenho"
Objetivo: na bateria o notebook corta desempenho para economizar. Na tomada e no modo certo, ele entrega o máximo.

1. Ligue o **carregador original** na tomada (carregadores fracos também limitam).
2. **Windows + I → Sistema → Energia e bateria** (ou **Energia**).
3. **Modo de energia** → **Melhor desempenho**.
4. Se o notebook tiver app do fabricante (ex.: Armoury Crate, Lenovo Vantage, MSI Center, OMEN Gaming Hub), escolha o modo **Desempenho/Turbo** ali também — o agente diz qual.

⚠️ Cuidados: esquenta mais e as ventoinhas fazem mais barulho. Use numa mesa, sem cobrir as saídas de ar. Se a opção não aparecer, o agente verifica o plano de energia.
↩️ Como desfazer: **Modo de energia** → **Equilibrado**.

## 5. Windows Update e reiniciar
Objetivo: correções do Windows e reiniciar limpam problemas e são exigidas antes dos testes.

1. **Windows + I → Windows Update**.
2. Clique **Verificar se há atualizações**.
3. Instale o que aparecer → **Reiniciar agora** quando pedir.
4. Antes de qualquer teste de desempenho, **reinicie o PC** e espere 2 minutos parado.

⚠️ Cuidados: em **Atualizações opcionais**, **não instale driver de vídeo** por ali — use o NVIDIA App / AMD Software / Intel. Não desligue o PC durante "Trabalhando nas atualizações".
↩️ Como desfazer: **Windows Update → Histórico de atualizações → Desinstalar atualizações** → escolha a atualização → **Desinstalar** (só com orientação do agente).
