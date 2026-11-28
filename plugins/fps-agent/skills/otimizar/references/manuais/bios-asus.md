Fonte(s): https://www.asus.com/support/faq/1042256/ · https://www.asus.com/support/FAQ/1046107/ · https://www.asus.com/support/FAQ/1012815 · https://dlcdnets.asus.com/pub/ASUS/mb/13MANUAL/E25269_AMD_800_Series_BIOS_manual_EM_WEB.pdf · https://www.intel.com/content/www/us/en/support/articles/000090831.html · Revisado em: 2026-11-28 · Validado em PC real: sim (ASUS AM5) — só as seções 1, 2, 3 e 5 (TUF GAMING X670E-PLUS, BIOS 3040→4005); o resto: não

# BIOS ASUS (ROG / TUF / PRIME / ProArt) — AMD AM4/AM5 e Intel 12ª–15ª / Core Ultra

Placa detectada: **{MODELO_PLACA}** · BIOS atual: **{VERSAO_BIOS_ATUAL}** · Processador: **{MODELO_CPU}** · Memória: **{VELOCIDADE_RAM}**

> ⛔ **NÃO MEXA — estas opções precisam ficar exatamente como estão**
> **Secure Boot**, **TPM / Firmware TPM / fTPM / PTT**, **SVM Mode** (AMD) ou **Intel Virtualization Technology / VT-d** (Intel) e, no Windows, a **Integridade de Memória**.
> O Rainbow Six Siege X exige Secure Boot + TPM 2.0 + Integridade de Memória (HVCI) para a ranqueada **Divisão Lendária (Legend Division)** ([fonte oficial da Ubisoft](https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/seasons/splitfire)), e a Integridade de Memória só funciona com a virtualização ligada. Se alguma tela sugerir mudar isso, **pare e avise o agente**.

Nomes de menu podem variar conforme o modelo e a versão da BIOS. Se não achar um item, use o botão **Search** no topo da tela da BIOS e digite o nome.

---

## 1. Entrar na BIOS
Objetivo: abrir a tela de configurações da placa-mãe (BIOS = o "painel" que liga antes do Windows).

1. Desligue o PC.
2. Ligue e aperte **Delete** (ou **F2**) várias vezes até aparecer a tela da BIOS.
3. Se abrir a tela simples (**EZ Mode**), aperte **F7** para ir ao **Advanced Mode** (tela completa).
4. Para salvar e sair: aperte **F10** → confirme **OK**. O PC reinicia.
5. Para sair **sem** salvar: aba **Exit** → **Discard Changes & Exit**.

Alternativa pelo Windows: Configurações → Sistema → Recuperação → **Inicialização avançada** → Reiniciar agora → Solução de problemas → Opções avançadas → **Configurações de Firmware UEFI** → Reiniciar.

⚠️ Cuidados: só mude o item que o agente pediu. Na dúvida, saia sem salvar.
↩️ Como desfazer: saia com **Discard Changes & Exit** — nada é gravado.

## 2. Ligar o perfil da memória (XMP / EXPO / DOCP)
Objetivo: fazer a memória RAM rodar na velocidade da caixa ({VELOCIDADE_RAM}); sem isso ela fica mais lenta e o jogo perde FPS mínimo.

1. Entre na BIOS e vá ao **Advanced Mode** (F7).
2. Abra a aba **Ai Tweaker**.
3. Clique em **Ai Overclock Tuner**.
4. Escolha conforme o seu caso ({PERFIL_RAM}):
   - Memória **EXPO** em AMD → **EXPO I**.
   - Memória só **XMP** em AMD → **DOCP I**.
   - Intel → **XMP I**.
5. Não escolha opções "**Tweaked**" (são ajustes mais agressivos).
6. Aperte **F10** → **OK**.
7. No Windows, confira: Gerenciador de Tarefas → Desempenho → Memória → **Velocidade** deve mostrar perto de {VELOCIDADE_RAM}.

⚠️ Cuidados: na primeira ligada depois disso a tela pode ficar **preta por 1–3 minutos** (a memória DDR5 está "treinando"). **Não desligue.** Se não ligar, veja a seção 6.
↩️ Como desfazer: Ai Tweaker → Ai Overclock Tuner → **Auto** → F10.

## 3. Conferir o boost do processador (Core Performance Boost / Turbo Boost)
Objetivo: garantir que o processador acelere sozinho quando o jogo pede. Desligado, ele fica preso na velocidade mínima de fábrica.

> Caso real: um PC estava com **Core Performance Boost = Disabled** e um Ryzen 7 7800X3D ficou travado em **4,2 GHz** (deveria subir até ~5,0 GHz).

**AMD**
1. Advanced Mode → aba **Ai Tweaker** → **Core Performance Boost** → deixe **Auto** (ou **Enabled**).
2. O mesmo item também existe em **Advanced → AMD CBS → Core Performance Boost** → deixe **Auto**.
3. F10 → OK.

**Intel** (pode variar conforme o modelo — procure por **Intel(R) Turbo Boost Technology** ou **Turbo Mode**)
1. Advanced Mode → **Advanced → CPU Configuration → CPU - Power Management Control**.
2. **Intel(R) Turbo Boost Technology** (ou **Turbo Mode**) → **Enabled**.
3. F10 → OK.

Conferir no Windows: com o jogo rodando, o Gerenciador de Tarefas → CPU → **Velocidade** deve passar de {CLOCK_BASE}.
⚠️ Cuidados: o normal de fábrica é ligado. Não mexa em **PBO**, "Core Tuning" ou voltagens.
↩️ Como desfazer: volte o item para o valor da foto/anotação anterior → F10.

## 4. Resizable BAR (Re-Size BAR / Smart Access Memory)
Objetivo: deixar o processador acessar toda a memória da placa de vídeo de uma vez. O ganho varia por jogo (pode ser zero no Siege) — o agente mede antes e depois.

Antes: o agente confirma que o Windows está em modo **UEFI** ({MODO_BIOS}). Se estiver "Herdado/Legacy", **não faça** esta seção.

Jeito rápido (EZ Mode): clique no botão **ReSize BAR** → **On** → F10.

Jeito completo (Advanced Mode):
1. **Boot → CSM (Compatibility Support Module) → Launch CSM** → **Disabled** (já costuma estar assim).
2. **Advanced → PCI Subsystem Settings → Above 4G Decoding** → **Enabled**.
3. Logo abaixo, **Re-Size BAR Support** → **Enabled** (ou **Auto**).
4. F10 → OK.
5. Conferir: Painel de Controle NVIDIA → Ajuda → Informações do sistema → **Resizable BAR: Sim**.

⚠️ Cuidados: desligar o CSM com Windows instalado em modo antigo (Legacy/MBR) impede o PC de ligar — por isso o agente confere antes.
↩️ Como desfazer: **Re-Size BAR Support** → **Disabled** (ou EZ Mode → ReSize BAR → **Off**) → F10. Não religue o CSM.

## 5. Atualizar a BIOS (ASUS EZ Flash 3)
Objetivo: instalar a BIOS {VERSAO_BIOS_NOVA}, que corrige bugs e melhora estabilidade/desempenho.

**Antes (obrigatório)**
1. Confirme o modelo **exato**: {MODELO_PLACA}. Uma BIOS de outro modelo pode estragar a placa.
2. Baixe a BIOS **só** do site oficial: {LINK_SUPORTE} → aba Driver e Ferramentas → BIOS e Firmware. Leia as notas: se pedirem uma versão intermediária antes, siga a ordem.
3. **Chave do BitLocker**: se o disco estiver criptografado, o Windows pode pedir a chave de recuperação depois da atualização. **Você** abre **account.microsoft.com/devicekey** (no celular ou em outro PC), confere se a chave deste PC aparece e anota no papel ou no celular. ⚠️ Nunca cole a chave no chat — ninguém (nem o agente) precisa vê-la.
4. 📸 **Só fotografar, NÃO alterar**: entre na BIOS e tire foto de **cada tela** (Main, Ai Tweaker, Advanced e submenus, Boot, Monitor/Qfan). Saia com **Discard Changes & Exit**.
5. Pendrive em **FAT32** (32 GB ou menos é o mais seguro). Descompacte o .zip e coloque o arquivo **.CAP** na raiz (fora de pastas).

**Durante**
1. Ligue o pendrive no PC (de preferência numa porta USB de trás).
2. Entre na BIOS → F7 (Advanced Mode) → aba **Tool** → **ASUS EZ Flash 3 Utility**.
3. Escolha o pendrive e clique no arquivo .CAP.
4. Confirme **Yes**. Espere a barra terminar; o PC reinicia sozinho (pode reiniciar mais de uma vez e ficar com tela preta por alguns minutos).

**Depois**
1. A BIOS nova volta tudo para o **padrão de fábrica**. É normal.
2. **Ligue de novo o XMP/EXPO/DOCP** (seção 2) — no PC real ele foi desligado pela atualização.
3. Confira **Core Performance Boost** (seção 3) e **Re-Size BAR** (seção 4).
4. Compare com as fotos e reaplique **só** o que o agente indicar.
5. Se o Windows pedir a chave do BitLocker, digite a chave anotada.
6. Se o jogo ou o Windows disserem que Secure Boot ou TPM estão desligados, **não mexa sozinho**: avise o agente.

⚠️ Cuidados: **nunca desligue o PC nem tire o pendrive durante a atualização** — pode deixar a placa sem ligar. Faça com o PC na tomada estável (sem quedas de luz previstas).
↩️ Como desfazer / recuperar:
- Algumas placas têm o botão **BIOS FlashBack** atrás (perto das USB): permite gravar a BIOS mesmo com o PC sem ligar. Confira no manual da {MODELO_PLACA}; o arquivo precisa ser renomeado com o **BIOSRenamer** que vem no download.
- Voltar para versão antiga nem sempre é permitido; só faça com orientação do agente.

## 6. Restaurar padrões se algo der errado
Objetivo: voltar a placa ao estado de fábrica quando o PC fica instável ou não liga.

**Se o PC liga, mas está instável**
1. Entre na BIOS → aperte **F5** (Load Optimized Defaults) → **OK**.
2. F10 → OK. Depois religue só o que o agente pedir (ex.: XMP).

**Se não ligou depois de ativar XMP/EXPO**
1. Espere **3 minutos** com a tela preta — a DDR5 pode demorar no primeiro treino.
2. Se não ligar, desligue e ligue de novo. Muitas placas ASUS voltam sozinhas e mostram "**Overclocking failed! Press F1 to Run SETUP**" → aperte **F1** e use **F5**.
3. Se nada funcionar: **Clear CMOS** (apaga as configurações): PC desligado → use o botão **Clear CMOS** atrás da placa (se existir) ou o jumper **CLRTC** indicado no manual. Sem os dois: tire o cabo de energia, tire a bateria redonda da placa por 5 minutos e recoloque.

⚠️ Cuidados: o Clear CMOS mexe dentro do gabinete só no caso da bateria/jumper — PC **desligado e fora da tomada**. Tenha a chave do BitLocker à mão.
↩️ Como desfazer: reaplique os ajustes desejados olhando as fotos (seção 5).
