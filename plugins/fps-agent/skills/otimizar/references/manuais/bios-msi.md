Fonte(s): https://download-2.msi.com/archive/mnu_exe/mb/AMDAM5800BIOS_English.pdf · https://download.msi.com/archive/mnu_exe/mb/AMDAM5BIOS.pdf · https://download-2.msi.com/archive/mnu_exe/mb/Intel800BIOS_English.pdf · https://www.msi.com/support/technical_details/MB_BIOS_Update · https://www.msi.com/blog/how-to-speed-up-your-ram-with-overclocking-the-ultimate-guide-to-enabling-xmp-and-expo · https://www.intel.com/content/www/us/en/support/articles/000090831.html · Revisado em: 2026-11-28 · Validado em PC real: não

# BIOS MSI (MAG / MPG / MEG / PRO) — AMD AM4/AM5 e Intel 12ª–15ª / Core Ultra

Placa detectada: **{MODELO_PLACA}** · BIOS atual: **{VERSAO_BIOS_ATUAL}** · Processador: **{MODELO_CPU}** · Memória: **{VELOCIDADE_RAM}**

> ⛔ **NÃO MEXA — estas opções precisam ficar exatamente como estão**
> **Secure Boot**, **TPM / fTPM 2.0 / PTT / Trusted Computing / Security Device Support**, **SVM Mode** (AMD) ou **Intel Virtualization Tech / VT-d** (Intel) e, no Windows, a **Integridade de Memória**.
> O Rainbow Six Siege X exige Secure Boot + TPM 2.0 + Integridade de Memória (HVCI) para a ranqueada **Divisão Lendária (Legend Division)** ([fonte oficial da Ubisoft](https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/seasons/splitfire)), e a Integridade de Memória só funciona com a virtualização ligada. Se alguma tela sugerir mudar isso, **pare e avise o agente**.

A MSI tem duas telas de BIOS:
- **Click BIOS 5** (placas série 600/700): menus **SETTINGS**, **OC**, **M-FLASH** na lateral.
- **Click BIOS X** (placas série 800, 2025+): menus **Advanced**, **Overclocking**, **Security**, **Boot**, **Save & Exit**.
Os caminhos abaixo trazem as duas. Se não achar um item, use a busca (**Ctrl+F**) e digite o nome.

---

## 1. Entrar na BIOS
Objetivo: abrir a tela de configurações da placa-mãe (BIOS = o "painel" que liga antes do Windows).

1. Desligue o PC.
2. Ligue e aperte **Delete** várias vezes até aparecer a BIOS.
3. Abre no **EZ Mode** (tela simples). Aperte **F7** para o **Advanced Mode** (tela completa).
4. Para salvar e sair: **F10** → confirme **Yes**.
5. Para sair **sem** salvar: **Esc** → não salvar (ou menu Save & Exit → **Discard Changes and Exit**).

Alternativa pelo Windows: Configurações → Sistema → Recuperação → **Inicialização avançada** → Reiniciar agora → Solução de problemas → Opções avançadas → **Configurações de Firmware UEFI**.

⚠️ Cuidados: só mude o item que o agente pediu. Na dúvida, saia sem salvar.
↩️ Como desfazer: saia sem salvar — nada é gravado.

## 2. Ligar o perfil da memória (A-XMP / EXPO / XMP)
Objetivo: fazer a RAM rodar na velocidade da caixa ({VELOCIDADE_RAM}); sem isso ela fica mais lenta e o jogo perde FPS mínimo.

Jeito rápido (EZ Mode):
1. No canto superior esquerdo, ache o botão de memória (**A-XMP/EXPO** em AMD; **XMP/iEXPO** em Intel).
2. Escolha **Profile 1** (ou **EXPO 1** / **XMP 1**).
3. **F10** → Yes.

Jeito completo (Advanced Mode):
- AMD: menu **OC** (ou **Overclocking**) → **A-XMP** ou **EXPO** → **Profile 1**.
- Intel: menu **OC** (ou **Overclocking**) → **Extreme Memory Profile (XMP)** → **Profile 1**.

Conferir no Windows: Gerenciador de Tarefas → Desempenho → Memória → **Velocidade** perto de {VELOCIDADE_RAM}.
⚠️ Cuidados: na primeira ligada a tela pode ficar **preta por 1–3 minutos** (DDR5 "treinando"). **Não desligue.** Se não ligar, veja a seção 6.
↩️ Como desfazer: volte o perfil para **Disabled/Standard** → F10.

## 3. Conferir o boost do processador (Core Performance Boost / Turbo Boost)
Objetivo: garantir que o processador acelere sozinho quando o jogo pede. Desligado, ele fica preso na velocidade mínima de fábrica.

> Caso real (outra marca): **Core Performance Boost = Disabled** deixou um Ryzen 7 7800X3D travado em **4,2 GHz** em vez de ~5,0 GHz.

**AMD**
1. Advanced Mode → **OC** (ou **Overclocking**) → **Advanced CPU Configuration** → **AMD CBS**.
2. **Core Performance Boost** → **Auto**.
3. F10 → Yes.

**Intel**
1. Advanced Mode → **OC** (ou **Overclocking**) → **Advanced CPU Configuration**.
2. **Intel Turbo Boost** → **Enabled**.
3. F10 → Yes.

Conferir: com o jogo rodando, Gerenciador de Tarefas → CPU → **Velocidade** acima de {CLOCK_BASE}.
⚠️ Cuidados: o normal de fábrica é ligado. Não mexa em **PBO**, "Game Boost", "Performance Switch" ou voltagens.
↩️ Como desfazer: volte o item ao valor anotado/fotografado → F10.

## 4. Resizable BAR (Re-Size BAR / Smart Access Memory)
Objetivo: deixar o processador acessar toda a memória da placa de vídeo de uma vez. O ganho varia por jogo (pode ser zero no Siege) — o agente mede antes e depois.

Antes: o agente confirma que o Windows está em modo **UEFI** ({MODO_BIOS}). Se estiver "Herdado/Legacy", **não faça** esta seção.

1. Confira que **BIOS UEFI/CSM Mode** está em **UEFI** (fica em SETTINGS → Advanced na Click BIOS 5, ou em Advanced na Click BIOS X; a subpasta pode variar — procure por "**CSM**").
2. Click BIOS 5: **SETTINGS → Advanced → PCIe/PCI Sub-system Settings**.
   Click BIOS X: **Advanced → PCIe Sub-system Settings**.
3. Se aparecer **Above 4G memory/Crypto Currency mining** (ou **Above 4G Decoding**) → **Enabled**.
4. **Re-Size BAR Support** → **Enabled**.
5. F10 → Yes.
6. Conferir: Painel de Controle NVIDIA → Ajuda → Informações do sistema → **Resizable BAR: Sim**.

⚠️ Cuidados: trocar CSM para UEFI com Windows instalado em modo antigo (Legacy/MBR) impede o PC de ligar — por isso o agente confere antes.
↩️ Como desfazer: **Re-Size BAR Support** → **Disabled** → F10. Não volte para CSM.

## 5. Atualizar a BIOS (MSI M-Flash)
Objetivo: instalar a BIOS {VERSAO_BIOS_NOVA}, que corrige bugs e melhora estabilidade/desempenho.

**Antes (obrigatório)**
1. Confirme o modelo **exato**: {MODELO_PLACA} (versões "WIFI", "II", "MAX" são placas diferentes).
2. Baixe **só** do site oficial: {LINK_SUPORTE} → Support → BIOS. Leia as notas: se pedirem uma versão intermediária antes, siga a ordem.
3. **Chave do BitLocker**: se o disco estiver criptografado, o Windows pode pedir a chave de recuperação depois da atualização. **Você** abre **account.microsoft.com/devicekey** (no celular ou em outro PC), confere se a chave deste PC aparece e anota no papel ou no celular. ⚠️ Nunca cole a chave no chat — ninguém (nem o agente) precisa vê-la.
4. 📸 **Só fotografar, NÃO alterar**: entre na BIOS e fotografe **cada tela** (EZ Mode, OC/Overclocking, SETTINGS/Advanced e submenus, Boot, Hardware Monitor). Saia **sem salvar**.
5. Pendrive **FAT32, até 32 GB** (a MSI pede isso). Descompacte o .zip e coloque os arquivos na **raiz** (fora de pastas).

**Durante**
1. Ligue o pendrive numa USB de trás.
2. Entre na BIOS → clique em **M-FLASH** → **Yes** (o PC reinicia no modo de atualização).
   Outra forma: aperte **Ctrl+F5** na tela de inicialização.
3. Escolha o pendrive e o arquivo da BIOS → confirme.
4. Espere terminar; o PC reinicia sozinho (pode demorar e ficar com tela preta).

**Depois**
1. A BIOS nova volta tudo para o **padrão de fábrica**. É normal.
2. **Ligue de novo o XMP/EXPO** (seção 2) — a atualização costuma desligar.
3. Confira **Core Performance Boost/Turbo** (seção 3) e **Re-Size BAR** (seção 4).
4. Compare com as fotos e reaplique **só** o que o agente indicar.
5. Se o Windows pedir a chave do BitLocker, digite a chave anotada.
6. Se o jogo ou o Windows disserem que Secure Boot ou TPM estão desligados, **não mexa sozinho**: avise o agente.

⚠️ Cuidados: **nunca desligue o PC nem tire o pendrive durante a atualização**. Não atualize a BIOS por programas dentro do Windows.
↩️ Como desfazer / recuperar: muitas placas MSI têm o botão **Flash BIOS Button** atrás (perto das USB), que grava a BIOS mesmo com o PC sem ligar. O arquivo precisa ter um nome específico — siga o manual da {MODELO_PLACA}. Voltar para versão antiga só com orientação do agente.

## 6. Restaurar padrões se algo der errado
Objetivo: voltar a placa ao estado de fábrica quando o PC fica instável ou não liga.

**Se o PC liga, mas está instável**
1. Entre na BIOS → aperte **F6** (Load optimized defaults) → Yes.
2. F10 → Yes. Depois religue só o que o agente pedir.

**Se não ligou depois de ativar XMP/EXPO**
1. Espere **3 minutos** com a tela preta — a DDR5 pode demorar no primeiro treino.
2. Se não ligar, desligue e ligue de novo. Muitas placas desistem do perfil sozinhas após algumas tentativas e ligam no padrão.
3. Se nada funcionar: **Clear CMOS** (apaga as configurações): PC desligado → botão **Clear CMOS** atrás da placa (se existir) ou o jumper **JBAT1** indicado no manual (pode variar). Sem os dois: tire o cabo de energia, tire a bateria redonda da placa por 5 minutos e recoloque.

⚠️ Cuidados: para bateria ou jumper, PC **desligado e fora da tomada**. Tenha a chave do BitLocker à mão.
↩️ Como desfazer: reaplique os ajustes desejados olhando as fotos (seção 5).
