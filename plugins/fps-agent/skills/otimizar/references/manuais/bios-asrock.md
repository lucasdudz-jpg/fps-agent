Fonte(s): https://download.asrock.com/Manual/Software/AMD%20X870/Software_BIOS%20Setup%20Guide_English.pdf · https://download.asrock.com/Manual/Software/Intel%20B860/Software_BIOS%20Setup%20Guide_English.pdf · https://www.asrock.com/support/BIOSUI.asp?cat=BIOS · https://asrock.com/support/BIOSIG.asp?cat=BIOS · https://techpowerup.com/review/asrock-b650e-steel-legend-wifi/5.html · https://www.intel.com/content/www/us/en/support/articles/000090831.html · Revisado em: 2026-11-28 · Validado em PC real: não

# BIOS ASRock (Taichi / Steel Legend / Phantom Gaming / Pro / Riptide) — AMD AM4/AM5 e Intel 12ª–15ª / Core Ultra

Placa detectada: **{MODELO_PLACA}** · BIOS atual: **{VERSAO_BIOS_ATUAL}** · Processador: **{MODELO_CPU}** · Memória: **{VELOCIDADE_RAM}**

> ⛔ **NÃO MEXA — estas opções precisam ficar exatamente como estão**
> **Secure Boot**, **TPM / AMD fTPM Switch / Intel PTT / Trusted Computing**, **SVM Mode** (AMD) ou **Intel Virtualization Technology / VT-d** (Intel) e, no Windows, a **Integridade de Memória**.
> O Rainbow Six Siege X exige Secure Boot + TPM 2.0 + Integridade de Memória (HVCI) para a ranqueada **Divisão Lendária (Legend Division)** ([fonte oficial da Ubisoft](https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/seasons/splitfire)), e a Integridade de Memória só funciona com a virtualização ligada. Atenção: na ASRock Intel o **VT-d** fica logo abaixo do **Re-Size BAR** (seção 4) — **não toque nele**. Se alguma tela sugerir mudar isso, **pare e avise o agente**.

Nomes de menu podem variar conforme o modelo e a versão da BIOS. Na ASRock os menus principais são **Main**, **OC Tweaker**, **Advanced**, **Tool**, **H/W Monitor**, **Security**, **Boot** e **Exit**.

---

## 1. Entrar na BIOS
Objetivo: abrir a tela de configurações da placa-mãe (BIOS = o "painel" que liga antes do Windows).

1. Desligue o PC.
2. Ligue e aperte **F2** ou **Delete** várias vezes até aparecer a BIOS.
3. Abre no **EZ Mode** (tela simples). Aperte **F6** para o **Advanced Mode** (tela completa).
4. Para salvar e sair: **F10** → **Yes**.
5. Para sair **sem** salvar: **Exit → Discard Changes and Exit**.

Alternativa pelo Windows: Configurações → Sistema → Recuperação → **Inicialização avançada** → Reiniciar agora → Solução de problemas → Opções avançadas → **Configurações de Firmware UEFI**.

⚠️ Cuidados: só mude o item que o agente pediu. Na dúvida, saia sem salvar.
↩️ Como desfazer: **Discard Changes and Exit** — nada é gravado.

## 2. Ligar o perfil da memória (XMP / EXPO)
Objetivo: fazer a RAM rodar na velocidade da caixa ({VELOCIDADE_RAM}); sem isso ela fica mais lenta e o jogo perde FPS mínimo.

**AMD (série 600/800)**
1. Advanced Mode (F6) → **OC Tweaker** → **DRAM Profile Configuration**.
2. **DRAM Profile Setting** → escolha o perfil **EXPO** ou **XMP** (o primeiro da lista, ex.: "EXPO 1" / "XMP 1").
3. **F10** → Yes.

**Intel** (pode variar — procure por "XMP")
1. Advanced Mode → **OC Tweaker** → **DRAM Configuration**.
2. **Load XMP Setting** → **Profile 1**.
3. **F10** → Yes.

Em algumas placas o **EZ Mode** não tem atalho para o perfil — use o Advanced Mode.
Conferir no Windows: Gerenciador de Tarefas → Desempenho → Memória → **Velocidade** perto de {VELOCIDADE_RAM}.
⚠️ Cuidados: na primeira ligada a tela pode ficar **preta por 1–3 minutos** (DDR5 "treinando"). **Não desligue.** Se não ligar, veja a seção 6.
↩️ Como desfazer: volte **DRAM Profile Setting** / **Load XMP Setting** para **Auto** → F10.

## 3. Conferir o boost do processador (Core Performance Boost / Turbo Boost)
Objetivo: garantir que o processador acelere sozinho quando o jogo pede. Desligado, ele fica preso na velocidade mínima de fábrica.

> Caso real (outra marca): **Core Performance Boost = Disabled** deixou um Ryzen 7 7800X3D travado em **4,2 GHz** em vez de ~5,0 GHz.

**AMD** (pode variar conforme o modelo — procure por **Core Performance Boost**)
1. Advanced Mode → **Advanced → AMD CBS** (às vezes dentro de **CPU Common Options**). Em algumas placas fica no **OC Tweaker**.
2. **Core Performance Boost** → **Auto**.
3. F10 → Yes.

**Intel**
1. Advanced Mode → **OC Tweaker → CPU Configuration**.
2. **Intel Turbo Boost Technology** → **Enabled**.
3. F10 → Yes.

Conferir: com o jogo rodando, Gerenciador de Tarefas → CPU → **Velocidade** acima de {CLOCK_BASE}.
⚠️ Cuidados: o normal de fábrica é ligado. Não mexa em **PBO**, "Base Clock" ou voltagens.
↩️ Como desfazer: volte o item ao valor da foto/anotação → F10.

## 4. Resizable BAR (Re-Size BAR / Smart Access Memory)
Objetivo: deixar o processador acessar toda a memória da placa de vídeo de uma vez. O ganho varia por jogo (pode ser zero no Siege) — o agente mede antes e depois.

Antes: o agente confirma que o Windows está em modo **UEFI** ({MODO_BIOS}). Se estiver "Herdado/Legacy", **não faça** esta seção.

1. **Boot → CSM** → confira que está **Disabled** (com Secure Boot ligado, já está assim).
2. AMD: **Advanced → PCI Configuration** → **Above 4G Decoding** → **Enabled** → **Re-Size BAR Support** → **Enabled**.
   Intel: **Advanced → Chipset Configuration** → **Re-Size BAR Support** → **Enabled** (se existir **Above 4G Decoding**, deixe **Enabled**).
3. F10 → Yes.
4. Conferir: Painel de Controle NVIDIA → Ajuda → Informações do sistema → **Resizable BAR: Sim**.

⚠️ Cuidados: com Windows em modo antigo (Legacy/MBR) o PC não liga com CSM desligado — por isso o agente confere antes. Não mexa no **VT-d** ao lado.
↩️ Como desfazer: **Re-Size BAR Support** → **Disabled** → F10. Não religue o CSM.

## 5. Atualizar a BIOS (ASRock Instant Flash)
Objetivo: instalar a BIOS {VERSAO_BIOS_NOVA}, que corrige bugs e melhora estabilidade/desempenho.

**Antes (obrigatório)**
1. Confirme o modelo **exato**: {MODELO_PLACA} (versões "WiFi", "/ICE", "-A" podem ser placas diferentes).
2. Baixe **só** do site oficial: {LINK_SUPORTE} → Support → BIOS. Leia as notas: se pedirem uma versão intermediária antes, siga a ordem.
3. **Chave do BitLocker**: se o disco estiver criptografado, o Windows pode pedir a chave de recuperação depois da atualização. **Você** abre **account.microsoft.com/devicekey** (no celular ou em outro PC), confere se a chave deste PC aparece e anota no papel ou no celular. ⚠️ Nunca cole a chave no chat — ninguém (nem o agente) precisa vê-la.
4. 📸 **Só fotografar, NÃO alterar**: entre na BIOS e fotografe **cada tela** (OC Tweaker e submenus, Advanced e submenus, Boot, H/W Monitor). Saia com **Discard Changes and Exit**.
5. Pendrive em **FAT32**. Descompacte o .zip e coloque o arquivo da BIOS na **raiz** (fora de pastas).

**Durante**
1. Ligue o pendrive numa USB de trás.
2. Entre na BIOS → **F6** (Advanced Mode) → menu **Tool** → **Instant Flash** (no EZ Mode também aparece na área de ferramentas).
3. A ferramenta mostra só as BIOS compatíveis. Escolha {VERSAO_BIOS_NOVA} → **Yes**.
4. Espere terminar e reinicie quando pedir.

**Depois**
1. Entre na BIOS (F2) → **Exit → Load UEFI Defaults** → **Save Changes and Exit** (a ASRock recomenda).
2. **Ligue de novo o XMP/EXPO** (seção 2) — a atualização e os padrões desligam.
3. Confira **Core Performance Boost/Turbo** (seção 3) e **Re-Size BAR** (seção 4).
4. Compare com as fotos e reaplique **só** o que o agente indicar.
5. Se o Windows pedir a chave do BitLocker, digite a chave anotada.
6. Se o jogo ou o Windows disserem que Secure Boot ou TPM estão desligados, **não mexa sozinho**: avise o agente.

⚠️ Cuidados: **nunca desligue o PC nem tire o pendrive durante a atualização**. Use só a ferramenta da ASRock — ferramentas de terceiros podem estragar a placa.
↩️ Como desfazer / recuperar: algumas placas têm o botão **BIOS Flashback** atrás, que grava a BIOS com o PC desligado. O arquivo precisa ter um nome específico — siga o manual da {MODELO_PLACA}. Se o Instant Flash não achar o arquivo: troque de pendrive/porta ou tire outros discos USB. Voltar para versão antiga só com orientação do agente.

## 6. Restaurar padrões se algo der errado
Objetivo: voltar a placa ao estado de fábrica quando o PC fica instável ou não liga.

**Se o PC liga, mas está instável**
1. Entre na BIOS → aperte **F9** (ou **Exit → Load UEFI Defaults**) → Yes.
2. F10 → Yes. Depois religue só o que o agente pedir.

**Se não ligou depois de ativar XMP/EXPO**
1. Espere **3 minutos** com a tela preta — a DDR5 pode demorar no primeiro treino.
2. Se não ligar, desligue e ligue de novo. Muitas placas desistem do perfil sozinhas após algumas tentativas e ligam no padrão.
3. Se nada funcionar: **Clear CMOS** (apaga as configurações): PC desligado → botão **Clear CMOS** atrás da placa (se existir) ou o jumper **CLRMOS1** indicado no manual (pode variar). Sem os dois: tire o cabo de energia, tire a bateria redonda da placa por 5 minutos e recoloque.

⚠️ Cuidados: para bateria ou jumper, PC **desligado e fora da tomada**. Tenha a chave do BitLocker à mão.
↩️ Como desfazer: reaplique os ajustes desejados olhando as fotos (seção 5).
