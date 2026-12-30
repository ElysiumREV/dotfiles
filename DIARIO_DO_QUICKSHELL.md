# Diário de ideias e decisões do Quickshell

Este é o documento canônico de contexto, decisões, roadmap e auditorias deste projeto. Atualizar este arquivo quando uma feature mudar de estado, uma preferência visual for decidida ou uma ideia nova surgir. Ao retomar trabalho, consultar primeiro **Estado atual**, **Decisões persistentes** e **Roadmap**; o apêndice preserva os planos antigos para contexto histórico.

Última consolidação: 2026-12-30.

## Visão do projeto

O Quickshell deve concentrar a interface diária do desktop: barra, menus, launcher, notificações, seletores e controles rápidos. Hyprland e os serviços especializados continuam responsáveis pelo trabalho de sistema.

- Hyprland cuida da sessão, janelas, workspaces e regras do compositor.
- NetworkManager, BlueZ, PipeWire, UPower e serviços equivalentes continuam realizando as operações de sistema.
- Manter `hyprlock` para bloquear a sessão até que uma solução própria tenha autenticação e comportamento de segurança comprovados.
- Abrir um gerenciador de arquivos instalado em vez de criar um dentro da shell.
- Recursos opcionais devem falhar com estado/mensagem claros se suas dependências não estiverem instaladas.
- Otimizar CPU e memória: menus sob demanda, imagens com tamanho assíncrono, timers só enquanto úteis, eventos em vez de polling quando houver API adequada.

## Decisões e preferências persistentes

- Recursos acionados por keybind precisam funcionar integralmente com teclado; mouse é complementar.
- Menus e pop-ups devem fechar quando perdem o foco, conforme o comportamento comum já usado no shell.
- Usar carregamento sob demanda em menus, pop-ups e conteúdo caro. Se houver animação de saída, manter o item carregado só até a animação terminar e descarregá-lo em seguida.
- Evitar polling contínuo. Preferir IPC/eventos; quando polling for inevitável, limitar intervalo e duração ao estado em que a informação é necessária.
- Manter histórico de clipboard apenas enquanto o QuickShell estiver rodando, com limites de quantidade e tamanho.
- Preservar o estado aberto/recolhido do calendário entre aberturas do painel durante a sessão.
- A identidade visual é Material 3 dinâmico via Matugen. Usar cores semânticas, superfícies em níveis e hierarquia consistente; não copiar diretamente uma linguagem visual incompatível.
- Estilos visuais são intercambiáveis (desde 2026-12-01): o Matugen continua sendo a paleta por trás de tudo, e um **estilo** decide como usá-la (papéis de cor, raios, espaçamentos, motion, fontes). O estilo ativo é `theme.style` no `settings.json` (`material` ou `terminal`, padrão `material`), podendo receber sobrescritas unificadas de geometria e efeitos (*Layout & effects*) sincronizadas entre Quickshell e Hyprland.
- O grupo direito da barra deve ganhar fundo colorido no hover/foco/seleção, sem uma borda luminosa ao redor.
- Preferir soluções simples, nativas e locais. Não duplicar serviços ou armazenar dados persistentes sem benefício claro.
- A UI, logs e comentários do código são em inglês; este diário permanece em português e deve ser atualizado a cada mudança relevante (feature, decisão ou limpeza).

## Estado atual das features

### Implementadas

- Barra com workspaces, bandeja, relógio, mídia, status do sistema e indicador da aplicação focada.
- O serviço MPRIS reconhece Spotify, YouTube Music e Spotifast, e usa o player ativo para metadados e controles de reprodução.
- Application Launcher com busca aproximada, ranking por uso e navegação por teclado.
- Seletor de wallpaper local e Wallhaven, com aplicação via `swww`/`awww` e geração de paleta Matugen.
- Clipboard History pelo IPC/keybind, apenas em memória durante a sessão; até 50 itens, limite de 32.768 caracteres por item e 524.288 caracteres no total. Não usa `cliphist`.
- Painel de áudio: saída padrão, mute do microfone, indicadores de captura e mixer por aplicativo; `pavucontrol` fica disponível para opções avançadas.
- Indicadores de microfone e câmera. A detecção de captura acompanha conexões PipeWire sem polling; acessos diretos V4L2 podem não aparecer e não há mute genérico de câmera.
- Painel unificado de controles e notificações: Wi-Fi, Bluetooth, Não Perturbe, brilho, mídia, notificações, mixer de volume, bateria e calendário. Detalhes de redes e Bluetooth começam recolhidos e, desde 2026-12-02, abrem logo abaixo dos botões Wi-Fi/Bluetooth, acima do brilho (vale para todos os estilos); wlogout é aberto por um único botão.
- O grupo da direita da barra inclui volume, anel circular de nível da bateria sem percentual, Wi-Fi e Bluetooth. Clicar no anel abre a aba Bateria do painel unificado; nela aparecem estado/carga, autonomia, potência, saúde/ciclos quando disponíveis e seleção de perfis de energia. Os dados extras são consultados apenas enquanto a aba está carregada.
- Calendário único (desde 2026-11-11): só existe o calendário do Arch Menu (`modules/SidebarCalendar.qml`), recolhível, iniciado no domingo e com estado recolhido/expandido guardado durante a sessão. Clicar no relógio da barra (ou Enter/Espaço com foco nele) chama `Notifications.toggleCalendar()`, que abre o painel com o calendário expandido no mês atual, ou fecha o painel se ele já estiver aberto naquele monitor. O antigo popup `modules/CalendarPopup.qml` (data por extenso e hora com segundos) foi removido.
- Seleção de screenshot por região ou janela: `hyprshot --freeze` cuida do congelamento, seleção, salvamento em `Pictures/Screenshots` e cópia para o clipboard.
- Menus carregados por demanda por monitor; estado/posicionamento considera o monitor-alvo.
- Preferências da barra em `settings.json`, carregadas/salvas via `Preferences.qml`; a aba Configurações permite controlar aplicativo em foco, data, bandeja, indicadores de dispositivos, status do sistema e mídia.
- Central de atalhos rápidos no ArchMenu: bloquear com `hyprlock`, abrir ações de sessão, launcher, histórico do clipboard e abrir `pavucontrol`. `SUPER+O` abre a aba e `SUPER+N` alterna DND; ambos ficam configuráveis em `~/.config/hypr/modules/keybinds.lua` e aparecem no cheatsheet do Hyprland. O botão DND permanece nos controles rápidos e o indicador aparece na barra quando ativo.
- A preferência persistente `launcher.prioritizeUsage` controla se o uso recente desempata resultados do launcher; quando desativada, resultados de mesma relevância ficam em ordem alfabética.
- A pasta escolhida no seletor de wallpapers fica salva em `wallpaper.directory` e também é usada para downloads do Wallhaven; valor vazio mantém `~/Pictures/Wallpapers` como padrão.
- A duração padrão dos pop-ups de notificação é ajustável entre 1 e 10 segundos na aba Configurações; timeout informado pelo aplicativo tem precedência e zero continua significando sem expiração.
- Sistema de estilos (2026-12-01): `styles/Style.qml` é o contrato com todos os tokens e os valores Material como padrão; `styles/Material.qml` é `Style {}` puro. O `Theme.qml` mantém a mesma API pública (`Config.Theme.<token>`), só que cada token repassa o estilo ativo, então os módulos não mudaram. Para adicionar um estilo: criar `styles/<Nome>.qml` sobrescrevendo só o que difere, registrar no mapa `styles` do `Theme.qml` e apontar `theme.style`. Id desconhecido cai em `material` com aviso no log. A paleta é injetada como `md3` pelo Theme, porque `styles/` importar `..` cria um ciclo de import (`Theme` → `styles` → `..`) que o QML não resolve.
  - Hyprland segue o mesmo modelo: `hypr/styles/material.lua` é o preset base (gaps, borda, rounding, blur, sombra, dim, animações; cores como *nomes de papel* do Matugen), `hypr/modules/style.lua` lê o id em `~/.local/state/quickshell/style` (arquivo ausente ou id inválido → `material`) e mescla o preset ativo por cima do base, chave a chave. O modo eco continua desligando efeitos por cima de qualquer estilo: no notebook, balanced fica sem blur, sombra, dim e transparência mas **mantém as animações** (desde 2026-12-02); só o power-saver desliga também as animações (`power.saver`). Quem grava esse arquivo será o futuro `scripts/apply_style.sh`.
  - Fontes do estilo terminal no `install.sh`: `ttf-iosevkaterm-nerd` (geral; variante Term para ícones de uma célula) e `otf-departure-mono` (AUR; só como fonte de destaque). OpenMono (2026-12-04, release v1.001 baixada do GitHub oficial pelo usuário, que prefere não usar o pacote do AUR) fica versionada em `~/.local/share/fonts/OpenMono`, copiada pelo `install.sh`: só `OpenMono Nerd` (4 estilos) e `OpenMono` largura normal em Regular/SemiBold/Bold + itálicos (~20 MB; o zip completo tem ~240 MB). Usos (2026-12-04, escolha do usuário: no terminal preferiu o Iosevka, mas quis o OpenMono no resto): no estilo Material, no lugar do JetBrains Mono (mesma largura de célula, 600): Hyprlock Material, kitty Material (`OpenMono Nerd` no `kitty.conf`; o preset terminal sobrescreve) e Zed Material (`buffer_font_family`). Fixos, sem depender do estilo: `monospace` do fontconfig (OpenMono antes do Hack), `font_family_monospace` do hyprtoolkit (template do matugen) e VS Code (editor e terminal integrado; ligaduras continuam desligadas como antes). Discord (Vencord) fica de fora por enquanto, a pedido do usuário.
  - Material mais Material (2026-12-04, pedido do usuário: o estilo tinha ficado ambíguo depois de tantos ajustes). Referência explícita: **Material 3 Expressive**. Fase 1 (tokens): interface em **Google Sans Flex** (variável, OFL, baixada de `google/fonts` e versionada em `~/.local/share/fonts/GoogleSansFlex`; fonte mono na barra deixava o Material com cara de terminal arredondado, então o OpenMono fica só em kitty/editores/Hyprlock/`monospace`); **opaco** (escolha do usuário): sem blur e sem transparência nas janelas inativas no Hyprland, kitty com fundo opaco; hierarquia por tom (`surface_container_*`) e sombra; cantos na escala do M3 (4/8/12/16/20/28 + pílula): `radiusSmall` 8, `radiusFloating` 28, campos de busca, grupos da barra e hover da bandeja em pílula (raio 999, o Qt limita à metade da altura); cards preenchidos sem contorno (`cardOutlineOpacity` 0; painéis flutuantes mantêm a borda, porque o Quickshell não desenha sombra e o Hyprland não aplica sombra em layers); seleção `container` (`secondary_container` + `on_secondary_container`, novo valor de `selectionStyle`). Fase 2 (2026-12-04): token `fontWeightStrong` substitui todo `font.bold` (Material `Font.Medium`, como a ênfase do M3; Terminal `Font.Bold`, igual ao que o bold dava); `font.bold: cond` virou `font.weight: cond ? fontWeightStrong : fontWeight`. Token `surfaceShadow` + `widgets/SurfaceShadow.qml` (`RectangularShadow` do QtQuick.Effects, filho da superfície com `z: -1`, herda opacidade e escala) nos overlays de tela cheia (launcher, clipboard, browser chooser, Google Drive, wallpaper, Wallhaven, logout); popups do tamanho do conteúdo (ArchMenu, mídia, sistema) ficam só com a borda, porque a janela não tem margem para a sombra. Terminal: sem sombra. Campo de busca do launcher passou a usar `radiusField` (pílula). Arquivo `.qml` **novo** exige reiniciar o processo do Quickshell: o hot reload não enxerga arquivos criados depois do início ("X is not a type"). Fase 3 (2026-12-04): `fontSizeLarge` 18 → 22 (title large do M3; os outros tamanhos já batiam com a escala: 11/12/14); token `fontAxesDisplay` (`{ROND: 100}` no Material, `{}` no Terminal) aplicado por `font.variableAxes` nos textos `fontSizeLarge` e na hora do relógio, porque o Qt só aplica eixos de fonte variável texto a texto; token `fieldStyle` + `Theme.fieldFill(opacidade)`: campos no Material usam `surface_container_high` (M3), no Terminal o véu translúcido de antes; vale para todo `ThemedTextField` e para a busca do launcher. Sombra nos popups da barra (ArchMenu, mídia, sistema, bateria) **não feita de propósito**: a janela tem o tamanho exato do conteúdo, então exigiria margem na janela, reposicionar o conteúdo e ajustar a região de clique, por uma sombra que no tema escuro quase não aparece (conferido no launcher).
  - Material, fase 4 (2026-12-04, itens escolhidos pelo usuário): **botões em pílula** com *shape morph* (`buttonPill` + `radiusButtonPressed`; `Theme.buttonRadius(altura, raioPróprio, pressionado)` devolve altura/2 em repouso e 8 pressionado, animado com a curva espacial rápida) em `ActionButton`, `LabelButton` e `IconButton` (botões de ícone viram círculos); **ripple** (`pressRipple`, `widgets/PressRipple.qml` sobre o `Ripple` do `QtQuick.Controls.Material.impl`, que recorta no raio do fundo e nasce do ponto do clique) nesses botões e no `SegmentedTabButton`; **ícones preenchidos no estado ativo** (`iconFillActive`; `Icons.axes(ativo)` liga o eixo FILL do Material Symbols e `Icons.renderType(ativo)` troca para FreeType, porque o renderizador padrão deixa buracos nos glifos preenchidos) no `IconButton` e `SegmentedTabButton` selecionados, nos tiles de Wi-Fi/Bluetooth ligados, nos cabeçalhos dos painéis e na rede/dispositivo conectado. Terminal desliga os três tokens. Cuidado: em `font { ... }` agrupado, o eixo vai como `variableAxes:` dentro do bloco e `renderType` fica fora (é do Text, não da fonte).
  - Animações (2026-12-04), todas pelos tokens de movimento (Material expressivo, Terminal curto e sem overshoot): **popups de notificação** viraram `ListView` sobre um `ListModel` sincronizado por id (`syncPopups`), no lugar do `Repeater` sobre array JS, que recriava todos os cards a cada mudança e reiniciava os timers dos que já estavam na tela; card novo entra deslizando da borda (`add`, e `populate` com um `Transition` **separado**, porque a janela é destruída quando não há popups e o primeiro card chega como população inicial; compartilhar o mesmo objeto deixava cards presos invisíveis), timeout/dispensar/arquivar deslizam o card para fora antes de chamar o serviço (`card.leave`), os de baixo sobem (`displaced`), e o resto (clique, app fechou) some com fade (`remove`). O objeto da notificação fica em `popupCache` (limpo no `syncPopups`, não no `onDestruction`, que gerava TypeError no reload). Atenção ao testar: a camada `notifications` tem `no_screen_share`, então capturas (grim) saem pretas; para conferir visualmente, trocar o namespace numa cópia temporária. **OSD** de volume/brilho: `OsdCard` entra e sai com opacidade + escala (sem overshoot, a janela tem o tamanho exato do card) e avisa `exitFinished()`; os OSDs mantêm a janela viva (`windowActive`) até a saída terminar. **Abas do ArchMenu**: um indicador só (`tabIndicator`) desliza até a aba selecionada, inclusive a engrenagem; `SegmentedTabButton.showIndicator: false` desliga o indicador próprio de cada aba; a página nova entra com fade e deslize de 24 px vindo do lado da aba clicada. Ajustes pedidos pelo usuário: indicador e deslize com a **mesma** duração (`motionFast × 1,3`) e curva **desacelerada** (`curveEnter`; curvas com overshoot ou a *standard*, que começa lenta, pareciam pausar ou atrasar); abas com `Layout.preferredWidth: 1` (larguras iguais que ignoram o texto: o peso maior da aba selecionada reorganizava a linha e mudava o destino da barrinha no meio do caminho, reiniciando o `Behavior`). **Painéis de Wi-Fi/Bluetooth** expandem a partir do tile: um único `reveal` 0→1 controla altura (`Layout.preferredHeight`), opacidade e `visible`, com `clip`.
  - Animações, segunda leva (2026-12-04), no mesmo ritmo aprovado nas abas (`motionFast × 1,3`, `curveEnter`): **barra**: `ModuleGroup` anima a largura (`Behavior on width` + `clip`), então título da janela/música, novos ícones de workspace e o relógio não fazem a barra pular; **listas de Wi-Fi e Bluetooth**: `modules/ListSync.js` espelha o array num `ListModel` por chave (nome da rede, com sufixo `#n` para SSID repetido; endereço do dispositivo) com inserções/remoções/`move` incrementais, e o `Column` anima `add` (fade) e `move` (deslize em y); delegates leem o objeto por `{ rev; return cache[key]; }`; **launcher**: destaque único (`highlight` do ListView, `highlightFollowsCurrentItem: false` + `Behavior on y`) que desliza entre as linhas; as linhas ficam transparentes quando selecionadas. Lista do launcher não anima entrada por tecla (piscaria a cada letra); **HintToolTip** e popup do **ThemedComboBox**: `enter` (fade + escala 0,94→1, o combobox a partir da borda do campo) e `exit` (fade); **popup da bateria**: só entrada (a janela fecha na hora ao tirar o mouse). Import de `.js` novo por caminho explícito carrega no hot reload (só tipos `.qml` novos exigem reiniciar o processo).
  - Propagação (2026-12-01): `services/StyleControl.qml` observa `Theme.styleId` e roda `scripts/apply_style.sh <id>`, que grava `~/.local/state/quickshell/style`, troca o symlink relativo `kitty/current-style.conf → styles/<id>.conf` (+ `SIGUSR1` no kitty) e faz `hyprctl reload config-only`. Só roda quando o id difere do arquivo de estado, então iniciar o shell não recarrega o Hyprland. Também troca `Vencord/themes/style.css → ../styles/<id>.css` (o Vencord vigia a pasta `themes/` e reestiliza o Discord aberto; o tema "Style" precisa estar ativado depois do Matugen M3; vale só para o Discord oficial com Vencord, o Phoenix/Sunbird não tem CSS). IPC: `qs ipc call shell setStyle <id>` e `cycleStyle`. Presets por programa só declaram o que difere do Material (`Style {}` no QML, merge em Lua, `include` no kitty).
  - Estilo `terminal` (decisões do usuário, 2026-12-01): cantos quadrados, borda de 2px, sem blur, transparência, sombra nem dim; animações rápidas (~0,3× no Hyprland, ~80–120 ms no Quickshell, sem overshoot) e janelas com `slide`; IosevkaTerm Nerd Font no geral e Departure Mono como `fontFamilyDisplay`. Kitty e demais programas seguem o estilo para manter coerência. Gaps seguem `gaps_out = 2 × gaps_in` (espaço entre janelas igual ao da borda da tela): Material 8/16, terminal 2/4 (diminuir sem zerar). Terminal usa borda inativa `outline_variant`; kitty no terminal: Iosevka 12, cursor bloco sem trail, margem 6 (escolhas do Claude, sujeitas a ajuste). Em aberto: onde usar a fonte de destaque, superfícies chapadas e seleção por inversão.
  - Settings (2026-12-01): seletor "Visual style" (dropdown com os estilos registrados no `Theme.qml`, via `StyleControl.setStyle`) acima do "Light mode". As opções do Settings mostram uma dica após ~2 s de hover (`widgets/HintToolTip.qml`; `PreferenceSwitch` ganhou a propriedade `hint`). A seção de DNS ainda não tem dicas.
  - Token `fontWeight` (2026-12-01): todo texto com `Config.Theme.fontFamily` que não define peso próprio usa `font.weight: Config.Theme.fontWeight` (Material `Font.Normal`; terminal `Font.DemiBold`, com tamanhos +1: 12/13/15/20). Textos novos devem seguir o mesmo padrão. Presets de estilo precisam de `import QtQuick` para usar enums como `Font.Bold`.
  - Título do app em foco: só corta com "…" acima de 480px (240 no modo compacto) ou ao encostar no grupo de mídia. Antes cortava sempre, porque as margens do texto (6+6) passavam dos 10px que o `ModuleGroup` soma ao `contentWidth`.
  - Tokens de forma (2026-12-01): não há mais raio nem borda de contêiner fixos nos módulos. `radiusFloating` (26), `radiusOsd` (20), `radiusField` (11), `borderWidth` (1; terminal 2), `cardOutlineOpacity` e `Theme.scaledRadius(n)` para raios avulsos e pílulas/círculos (`height / 2`), que zera com `radiusScale: 0`. Anéis de foco (`activeFocus ? 1 : 0`) continuam fixos de propósito. Código novo deve usar esses tokens em vez de números. Terminal: painéis com a cor do fundo, cards com um tom acima e contorno forte. Decisão do usuário: manter o layout/design atual; mudar só o que for token.
  - GPU na barra (2026-12-01): `SystemStats` detecta a fonte uma vez na inicialização — `gpu_busy_percent` do amdgpu no sysfs (lido como /proc, sem processo; AMD tem prioridade como no `install.sh`) ou `nvidia-smi` se ele de fato responder; sem fonte, o GPU fica oculto. Mesmo intervalo da CPU (15 s só com a barra, 2 s com o popup); o valor do amdgpu é instantâneo, não média.
  - CPU/memória na barra: token `systemStatusStyle` — Material `ring` (ícone dentro do anel de uso), terminal `text` (`CPU 15% │ MEM 59%`, rótulo na cor de destaque, um espaço até o valor e largura fixa completada à direita). O usuário achou os ícones Nerd desalinhados no anel.
  - Workspace ativo: token `workspaceIndicator` — Material `fill` (círculo atrás do ícone), terminal `underline` (linha de 3px abaixo, que desliza). O usuário achou o quadrado preenchido pesado demais no terminal. Terminal também sem fundo nos workspaces ocupados (`workspaceOccupiedBackground: false`), só o ícone. No modo sublinhado o numeral do workspace ativo vazio usa a cor de destaque.
  - Ícones (2026-12-01): nomes de ícone continuam sendo nomes Material Symbols; `Icons.qml` traduz para glyphs Nerd Font (conjunto Material Design Icons, codepoints do `glyphnames.json` v3.5.1, conferidos no charset da IosevkaTerm) quando `iconStyle` é `nerd` (terminal). Padrão em todo ícone: `text: Config.Icons.glyph(nome)` + `font.family: Config.Icons.familyFor(text)`; nome sem tradução continua em Material Symbols. Ícone novo: adicionar a entrada em `nerdCodes`. O coração do player usa `favorite_outline` no modo Nerd (no Material é o eixo FILL).
  - Seleção (2026-12-01): token `selectionStyle` (`layer` no Material, `invert` no terminal) com `Theme.selectionFill(corDaCamada)` para o fundo da linha selecionada e `Theme.onSelection(cor, selecionado)` para textos/ícones dela. Aplicado no launcher (lista e linha de cálculo/comando), clipboard, BrowserChooser, GoogleDriveChooser, cheatsheet de atalhos e ComboBox. Listas de Wi-Fi/Bluetooth não têm seleção por teclado e ficaram como estão.
  - Fora do Quickshell também seguem o estilo: Hyprlock (`hyprlock-style.conf → hyprlock/styles/<id>.conf`; terminal com relógio em Departure Mono de peso normal, campo quadrado com contorno de 2px, sem sombra e wallpaper bem escuro (brilho 0,2). O `brightness` do hyprlock só é aplicado no passe de blur, então o terminal usa um blur mínimo (tamanho 1, 1 passe) que mantém a imagem nítida) e Zed (linhas `// managed by apply_style.sh` no topo do `settings.json`, vindas de `zed/styles/<id>.jsonc`; Material sem linhas). Validar o Hyprlock sem bloquear a tela: `hyprlock -v --display wayland-inexistente` mostra erros de config e sai.
  - Pendências para estilos que mudam a estrutura: molduras com título na borda (`Frame`); fonte/cantos de GTK e Qt (adw-gtk3, Darkly/Kvantum) ainda não seguem o estilo.
- Volume e brilho acionados por IPC conforme os atalhos existentes.
- Scripts necessários do projeto estão dentro do diretório do QuickShell (`scripts/`). O projeto não depende mais de `~/.config/scripts/updateWall.sh` (removido em 2026-11-06); `services/WallpaperManager.qml` chama `scripts/apply_colors.sh`. O `config.toml` do Matugen só gera arquivos (sem `post_hook`); todos os hooks (Kitty, GTK, KDE, Neovim, Pywalfox, Spotifast) ficam em `scripts/apply_colors.sh`, cada um opcional e com aviso em caso de falha. Gera também `~/.config/hypr/hyprlock-colors.conf`, incluído pelo `hyprlock.conf`.
- `scripts/smoke-test.sh` abre e fecha todos os painéis via IPC e falha se o log do Quickshell registrar `TypeError`, `ReferenceError`, binding loops ou similares; deve ser rodado na sessão após refatorações.
- Wallpaper, Clipboard e Wallhaven foram alinhados visualmente ao Application Launcher: superfície flutuante Material, desktop visível, cantos e espaçamentos coerentes, destaque de foco e scrollbars temáticas. Quickshell recarregou sem erros QML aparentes em 2026-10-16.
- **Left Sidebar de IA multi-backend (2026-12-16 a 2026-12-29):** `modules/LeftSidebar.qml`, `services/AiChat.qml`, `scripts/ai-chat.py` e `modules/AiMarkdown.js`, acionada por `SUPER+SHIFT+A` ou pelo botão discreto `auto_awesome` na esquerda da barra (`bar.showAiButton`). Arquitetura extensível por abas (`tabs`, pronta para novas abas além da IA). Detecta e alterna entre Ollama local, CLIs instalados (`agy`, `claude`, `codex`, `opencode`; `gemini_cli` removido em 2026-12-29 por não ser usado) e chaves de API (`gemini_api`, `openai`, `openrouter`, `anthropic`, `custom`, salvas fora dos dotfiles em `~/.local/share/quickshell/ai_secrets.json` com permissão `0600`). Streaming com renderização Markdown, seletor dinâmico de modelos (incl. `opencode models`), sem persistência de conversas em disco e com limite de histórico em memória (`maxMessages: 60`).
- **Workspaces por monitor (2026-12-17):** `modules/Workspaces.qml` em par com `hypr/modules/monitor_workspaces.lua` — cada monitor independente exibe seu próprio bloco de 10 workspaces (1..10 no primário, 11..20 no 2º, etc.) mantendo ordenação determinística de monitores.
- **Auditoria e limpeza (2026-12-22):** correções de overlays/processos/IA, remoção de código morto/órfão e remoção da fonte `OpenMono` (voltando para JetBrains Mono / IosevkaTerm Nerd Font + Google Sans Flex).
- **QuickActions separados na barra (2026-12-28):** `modules/QuickActions.qml` agrupa os toggles clicáveis diretos (microfone com tooltip em `Microphone.qml`, cafeína, luz noturna e perfil de contexto ativo) em uma pílula própria (`backgroundVisible: true`), fora do `deviceGroup` (assim o bloco da direita só abre o menu sem risco de cliques acidentais). Posição configurável em Settings → Bar (`bar.quickActionsPosition`: `"right"` padrão ou `"left"`, movendo também o `RecordingIndicator`).
- **Controles unificados *Layout & effects* (2026-12-28):** seção na aba Appearance (`SettingsWindow.qml`) que ajusta ao vivo **Quickshell e Hyprland juntos**, herdando o estilo ativo quando em `-1`/`"auto"` e com botão **Reset**: `borderWidth` (0–4 px), `rounding` (0–24 px, escalando todos os raios e `screenRadius`), `gaps` (0–24 px, `gaps_out = 2x`), `surfaceOpacity` (70–100 %, aplicado às superfícies do Quickshell e `inactive_opacity` do Hyprland), `shadowMode` + `shadowSize` (`SurfaceShadow.qml` + `decoration.shadow`) e `blurMode` + `blurSize` (com `layer_rule` condicional `quickshell-blur` e `ignore_alpha = 0.2` em `hypr/modules/looknfeel.lua`). `services/StyleControl.qml` grava `~/.local/state/quickshell/overrides` (lido por `hypr/modules/style.lua`) com debounce de 150 ms e `hyprctl reload config-only`.
- **Hover summary popups para Volume, Rede e Bluetooth (2026-12-28):** `modules/VolumeSummaryPopup.qml`, `modules/NetworkSummaryPopup.qml` e `modules/BluetoothSummaryPopup.qml` seguem o padrão do `BatterySummaryPopup.qml` (delay 400 ms, `LazyLoader`, zero polling, suprimidos ao clicar e enquanto o `ArchMenu` estiver aberto). Mostram barra de volume + dispositivo de saída + mic/apps ativos; Ethernet/Wi-Fi + sinal + DNS ativo (`DnsControl`); estado Bluetooth + dispositivos conectados com bateria reportada pelo BlueZ + DND. Ícone `speaker` mapeado em `Icons.qml`.
- **BrowserChooser atualizado (2026-12-28 a 2026-12-29):** suporta Firefox (todos os perfis), LibreWolf (`Privacy`), Google Chrome (`Work / study`), Helium (se instalado) e Ladybird com perfil único `default` unificado.
- **Layout `Notch` da barra e animações em 2 fases (2026-12-29 a 2026-12-30):** nova opção `bar.layout` (`"full"` ou `"notch"`) em Settings → Bar. No modo `Notch`, o fundo da barra fica transparente (`barMask` com `color: "transparent"`), os cantos da tela ocultam, os módulos centrais ficam numa aba acoplada no topo (`centerNotch`, altura `36px` e `exclusiveZone` exato de `36px` sem espaço morto acima do `gaps_out`), e os módulos laterais flutuam em pílulas alinhadas horizontalmente a `effectiveGaps * 2`. Animações GPU via `Translate`: entrada cadenciada no startup (centro desce do topo, laterais entram das bordas com stagger; no `Full`, barra inteira desce), transição em 2 fases ao trocar `Full` ↔ `Notch` (saída completa → troca invisível → entrada), e show/hide em 2 fases em `ModuleGroup.qml` e `Clock.qml` (sem bindings declarativos em `revealProgress`/`dateOpacity` para nunca "estalar" no primeiro clique: no `Notch` sobe `-26px` antes de recolher largura; no `Full` faz fade; a data só faz fade-in depois que o relógio/notch termina de expandir).
- **Localização do diário (2026-12-30):** movido de `configurations/home/ely/.config/quickshell/DIARIO_DO_QUICKSHELL.md` para a raiz do repositório (`DIARIO_DO_QUICKSHELL.md`), acompanhado de `AGENTS.md` na raiz.

### Checklist de validação manual (2026-11-06)

Antes de qualquer teste manual, rode `scripts/smoke-test.sh` (abre e fecha 9 painéis e falha se o log mostrar erros de QML; aceita `--reload`). Ele não clica em nada; os itens abaixo continuam manuais.

- [X] **Mixer** (`SUPER+O` → Mixer, ou `qs ipc call shell toggleVolumeMixer`): arrastar o volume geral e o de um app tocando som; mute geral e por app; trocar dispositivo de saída/entrada nos dropdowns.
- [X] **Wi-Fi**: expandir/recolher, ícones de sinal e cadeado, conectar a rede salva, conectar a rede com senha (campo recebe o foco), "Show all networks", atualizar.
- [X] **Bluetooth**: expandir, escanear, conectar/desconectar, parear com PIN/confirmação, esquecer dispositivo; expandir um fecha o outro.
- [X] **Visual**: cantos dos cartões (raios 8/12/16), rótulos de 11 px nos cartões de 68 px do mixer, botões de 32 px, espaçamento perto dos sliders.
- [ ] **Teclado** (Enter agora age como clique, conferir): Tab percorre os controles do painel e da barra com anel de foco visível (incl. indicador de CPU/memória e switches das Configurações).
- [X] **Gravação de tela** (aba Atalhos): gravar em modo Screen e em modo Window (seletor do portal), com e sem microfone/áudio do sistema; conferir o indicador vermelho na barra (clique para parar), a notificação "Recording saved" e o vídeo em `~/Videos`.
- [ ] **Modo claro**: ligar "Light mode" nas Configurações (ou `toggleColorMode`), esperar ~10 s e percorrer barra, Arch Menu (todas as abas), launcher, notificações e seletores; voltar para escuro.
- [X] **hyprlock**: bloquear (`SUPER+L`) e conferir se as cores acompanham o wallpaper (`hypr/hyprlock-colors.conf`).
- [ ] **Notificações** (use `scripts/notify-test.sh all`): imagens, botões de ação, urgências, timeouts do aplicativo, Não Perturbe, arquivar/remover, limpar, reload e múltiplos monitores.
- [X] **Perfis de energia** (aba Bateria): o perfil ativo reflete `powerprofilesctl get` e a troca funciona.
- [X] **Screenshot, MPRIS/Spotifast e wlogout**: região/janela, metadados e controles do player, ações de sessão pelo teclado.

### Em validação ou polimento
- Mixer (2026-11-23): cada app mostra a porcentagem do volume à direita do nome, como a linha do volume geral.
- Cartão do player, segunda rodada (2026-11-23; o usuário não notou diferença na primeira, de ~265 para ~230 px): sem a linha de cabeçalho "Spotifast" + X (o nome do player foi para a linha do álbum, "álbum · player", e o cartão fecha com Esc ou clique fora); tempos na mesma linha da barra de progresso (`2:20 ━━━ 3:28`); capa de 64 px (56 no layout compacto); coração centralizado na altura. Estimativa: ~160 px.
- Cartão do player mais compacto (2026-11-23, usuário achou espaço sobrando): a altura era fixa (210 px + 44 com o progresso) e a linha da capa esticava (`fillHeight`) para ocupar a sobra, criando faixas vazias. Agora a altura acompanha o conteúdo; título/artista/álbum ficam centralizados ao lado da capa; espaçamentos menores (8 px entre blocos, 2 px entre as linhas de texto) e o slider de progresso com 20 px de altura em vez de 28, com os tempos logo abaixo. Validar visualmente.
- Mixer com muitos apps (2026-11-23, relato do usuário: "às vezes faltam algumas"): a lista que o mixer recebe estava completa (conferido na instância real com um IPC de diagnóstico temporário: Spotifast e ZapFast presentes). A causa provável era a exibição: a lista de apps ficava numa caixa fixa de 180 px (~3 linhas de ~55 px), e as demais ficavam escondidas numa rolagem interna com barra fina. Agora a caixa tem a altura do conteúdo, até ~32 % da altura da tela, e só então rola. Streams com o mesmo nome (várias abas do navegador) ganham número: "Firefox (1)", "Firefox (2)". Validar abrindo o Mixer com vários apps tocando.
- Luz noturna/gamma (hyprsunset) e modo cafeína (2026-11-23):
  - **Layout**: a linha de abas do Arch Menu ficou apertada (4 abas + engrenagem + cafeína + Não Perturbe; "Shortcuts" encostava na engrenagem). Cafeína e Não Perturbe foram para o cabeçalho, ao lado de fechar e desligar; a linha de abas ficou só com as abas e as Configurações.
  - **Display (hyprsunset)**: `services/DisplayFilter.qml` usa o IPC do hyprsunset 0.4 (`hyprctl hyprsunset temperature|gamma`); o hyprsunset já sobe no autostart (`hypr/modules/autostart.lua`) e não há `hyprsunset.conf` (sem agendamento que brigue com o menu). Seção abaixo do brilho no Arch Menu: slider de gamma (20–100 %; o mínimo evita tela preta), chamado "Brightness (gamma)" quando não há backlight (monitor do desktop, onde o `brightnessctl` não funciona) e "Gamma" no notebook; switch "Night light" com a temperatura no rótulo e slider de calor (6000 K neutro → 2500 K). Mover o slider de calor liga a luz noturna. O envio espera 120 ms sem movimento (arrastar não dispara um processo por pixel). Preferências em `settings.json` → `display` (`nightLight`, `temperature` 4000, `gamma` 100), reaplicadas ao iniciar (o serviço sobe no `shell.qml` e tenta por ~30 s se o hyprsunset ainda não estiver de pé). O `hyprctl` sai com 0 mesmo em erro ("invalid command"), então o sucesso é decidido pela saída ("ok" por comando). IPC `toggleNightLight`. Testado: 6000→4000 K e de volta, gamma intacto.
  - **Cafeína** (`services/Caffeine.qml`): botão `coffee` ao lado do Não Perturbe no Arch Menu, ícone na barra enquanto ativo (clique desliga) e IPC `toggleCaffeine`. Usa o `IdleInhibitor` nativo do Quickshell na janela da barra; o hypridle respeita inibidores Wayland (não há `ignore_wayland_inhibit`). Dura a sessão. Testado o ícone na barra via IPC; não testado esperar o tempo do hypridle com ela ligada.
  - Cheatsheet: rótulos para `toggleCaffeine` e `toggleNightLight`.
- DNS também no cabo e correção do foco do painel (2026-11-23):
  - **Ícone de cabo na barra**: com um dispositivo `DeviceType.Wired` conectado (`Quickshell.Networking`, por eventos), o indicador de rede mostra `lan` na cor de destaque, com prioridade sobre o Wi-Fi (o cabo normalmente é a conexão principal); o nome acessível vira "Wired connection" (e cita a Wi-Fi se também estiver conectada). Sem cabo, nada muda. Conferido: sem cabo o ícone de Wi-Fi segue igual e a fonte tem o glifo `lan`; não testado com cabo real.
  - **DNS para conexão cabeada**: antes só a Wi-Fi ativa era considerada (status, sincronização ao conectar e a seção no painel de Wi-Fi); o padrão já era gravado nos perfis de cabo, mas um cabo novo não o recebia e não havia onde escolher no cabo. Agora `dns.sh status` escolhe a conexão principal, Wi-Fi ou cabo, a que tem a rota padrão de menor métrica (testado com rotas simuladas: cabo métrica 100 ganha da Wi-Fi 600), e informa `type=wifi|wired`. O `DnsControl` acompanha o `nmcli monitor` (fluxo de eventos do NetworkManager, sem polling; religa se sair), então ligar o cabo dispara a sincronização. A seção virou `modules/archmenu/DnsSection.qml`: aparece no painel de Wi-Fi (quando a principal é Wi-Fi) e no fim da aba Configurações (sempre, com "(wired)" no título quando é cabo). Não testado com cabo de verdade (não havia adaptador conectado).
  - **Painel desligava o Wi-Fi**: ao abrir, o Arch Menu focava o botão de ligar/desligar o Wi-Fi. Abrindo por IPC enquanto se digita em outra janela, um Enter/Espaço caía nesse botão; aconteceu duas vezes durante testes por captura de tela (o log do NetworkManager mostra `radio-control wireless-enabled:off` pelo PID do quickshell). O risco aumentou quando o Enter passou a acionar botões (2026-11-07). Agora o painel foca a si mesmo ao abrir; o Tab continua levando aos controles.
  - `BluetoothControl.stopScan()` só para a busca se ela estiver ativa (o BlueZ avisava "No discovery started").
- Calculadora/comandos no launcher e perfis de contexto (2026-11-22):
  - **Calculadora** (`modules/Calculator.js`): parser próprio (descida recursiva), sem `eval`, então o texto digitado nunca roda como código. Aceita `+ - * / % ^ × ÷`, parênteses (um `)` faltando no fim é tolerado enquanto se digita), vírgula decimal (`2,5*3`), multiplicação implícita (`2(3+4)`, `2pi`), funções (`sqrt cbrt abs round floor ceil ln log log2 exp sin cos tan asin acos atan`, em radianos) e as constantes `pi`/`π`/`e`. Porcentagem: `200*15%` = 30 e `200+15%` = 230. Convenções: `-3^2` = -9, `2^3^2` = 512, `sqrt(9)^2` = 9. Números soltos e nomes de apps não viram conta. Testado com ~30 expressões. O resultado aparece no topo do launcher ("= …") e Enter copia.
  - **Comandos**: `> comando` roda em segundo plano (`sh -c`); se falhar, notifica "Command failed" com as últimas linhas da saída. Shift+Enter abre no kitty (`--hold`). Testado o invólucro: sucesso sem aviso, falha com notificação.
  - O resultado especial fica selecionado por padrão; ↓ desce para os apps e ↑ volta. Rodapé: "= math · > command".
  - Bug encontrado no teste: o motor JS do QML não tem `String.trimStart()`; o modo comando dava `TypeError` e nunca ativava. Trocado por `replace(/^\s+/, "")`.
  - **Perfis de contexto** (`services/ContextProfiles.qml`, seção "Profiles" na aba Atalhos, IPC `toggleProfile <focus|gaming|battery>` e `clearProfile`): Focus = Não Perturbe; Gaming = Performance + Não Perturbe; Battery = Power Saver + brilho 30 %. São alternâncias: ativar guarda o Não Perturbe, o perfil de energia e o brilho atuais; trocar de perfil parte desses valores; desativar restaura. Duram a sessão, como o Não Perturbe. Wallpaper por perfil ficou de fora (regenerar a paleta do Matugen é lento). Testado por IPC: balanced/15 % → Battery (power-saver/30 %) → Gaming (performance, brilho de volta) → desligado (balanced/15 %).
  - **Brilho arredondava para baixo**: `Brightness.setBrightness` usava `Math.floor(valor * 100)`, e `0.15 * 100` = 14,999…, então restaurar 15 % dava 14 % (afetava também os passos de ±5 %). Agora usa `Math.round`.
  - **Barras de rolagem em listas vazias**: o `ThemeScrollBar` aparecia com tamanho mínimo quando a lista estava vazia (fração visível 0). Agora só aparece quando há o que rolar.
  - Smoke test: 11 painéis sem erros de QML.
- Bateria fraca, limite de carga e exceções de DNS fora do backup (2026-11-22):
  - **Aviso de bateria fraca** (`services/BatteryAlerts.qml`, iniciado no `shell.qml`): notificação em 20 % e 10 % ("Battery low") e em 5 % ("Battery critical", urgência crítica, fica até ser fechada), com o tempo restante. Cada nível avisa uma vez por descarga; ligar o carregador rearma. Ao começar já abaixo de um nível, avisa só o mais baixo cruzado (não os três). Por eventos do UPower, sem polling. Antes não havia aviso nenhum, só a cor do anel. Testado com bateria simulada: 20 → 10 → recarga → 8 (um aviso) → 5 (crítico).
  - **Limite de carga** (`services/ChargeLimit.qml` + switch "Limit charging" no fim da aba Bateria; linha "Charge limit on" no cartão de hover): UPower 1.91 `EnableChargeThreshold` via `busctl`, porque o Quickshell não expõe essas propriedades. Polkit permite na sessão ativa sem senha (`org.freedesktop.UPower.enable-charging-limit`, `allow_active: yes`). Neste Lenovo não há limiares numéricos (`ChargeStart/EndThreshold` = 0): o kernel usa o `charge_types` "Long_Life" (modo de conservação); hoje está em `Fast`. Lido sob demanda (ao abrir a aba ou o cartão). Não foi ligado no teste: desligar depois provavelmente deixaria `Standard` em vez do `Fast` atual. Validar na sessão e conferir `/sys/class/power_supply/BAT0/charge_types`.
  - **Exceções de DNS fora do `settings.json`**: agora ficam em `Quickshell.statePath("dns-overrides.json")` (`~/.local/state/quickshell/by-shell/<id>/`), que não entra no backup; o `settings.json` (copiado para o repositório público de dotfiles) guarda só o padrão. A lista estava vazia, então não houve migração; a chave antiga `overrides` foi removida do `settings.json`.
  - Smoke test: 11 painéis sem erros de QML.
- Aleatório, repetir e like no cartão do player (2026-11-22):
  - **Aleatório e repetir** via MPRIS (`shuffle`, `loopState`), então funcionam em qualquer player que os suporte; os botões só aparecem quando o player suporta. Repetir alterna desligado → playlist → faixa (ícone `repeat_one` na faixa). Ativos ficam na cor de destaque com um ponto embaixo. O MPRIS do Spotifast expõe `LoopStatus` e `Shuffle` graváveis (conferido com `busctl`).
  - **Like** (`favorite`) só para o Spotifast, porque não existe no MPRIS: `spotifast like` alterna e `spotifast now-playing --raw` informa o campo `saved`. O estado é lido ao abrir o cartão e a cada troca de faixa (sem polling); o botão muda na hora e é confirmado depois que o comando termina. Coração cheio quando salvo, usando o eixo `FILL` da fonte variável Material Symbols (`font.variableAxes`). Spotify oficial ficaria só com a Web API (login), não implementado.
  - Teclado no cartão: S aleatório, R repetir, L like.
  - Conferido por captura com o Spotifast aberto: coração vazado (não salva), progresso 0:00/4:55, aleatório e repetir visíveis. Like, aleatório e repetir não foram clicados no teste para não mexer na conta/reprodução do usuário.
- Melhorias pequenas + progresso da música (2026-11-22):
  - **Calendário**: roda do mouse troca o mês (para baixo = próximo; usa o `WheelAccumulator`); PageUp/PageDown trocam o mês e Home volta para hoje com o foco em qualquer botão do calendário; "•" no título quando outro mês está aberto, e clicar no título volta ao mês atual (ideias anotadas do end-4).
  - **Clipboard**: remover um item só, pelo X que aparece no item (hover, seleção ou foco), por Delete no item focado ou por Shift+Delete no campo de busca (Delete sozinho continua apagando texto). Se o item removido for o conteúdo atual do clipboard, o clipboard também é esvaziado, para não dar para colar algo sensível que foi removido. Nova função `ClipboardHistory.remove(id)`.
  - **Mídia na barra pelo teclado**: entra no Tab, com anel de foco; Enter/Espaço abrem o cartão do player e ←/→ trocam de faixa.
  - **Barra de progresso da música** (`MediaPopup`): slider com tempo decorrido e duração, visível quando o player informa posição e duração. Arrastar ou clicar avança (só se o player permitir `canSeek`; sem isso a barra só mostra e não tem handle). O seek acontece ao soltar (`live: false`), para a atualização da posição não brigar com o arrasto. O MPRIS não envia a posição sozinho durante a reprodução: um timer de 1 s chama `positionChanged()` apenas com o cartão aberto e a música tocando. No cartão, Espaço toca/pausa e ←/→ avançam/voltam 5 s (ou trocam de faixa se o player não permitir seek). `Media` ganhou `position`, `length`, `hasProgress`, `canSeek`, `refreshPosition()`, `seekTo()` e `formatTime()`.
  - Smoke test: 11 painéis sem erros de QML. Não testado com player real (nenhum tocando durante a mudança): validar a barra no Spotify/YouTube Music, o calendário com a roda e o X do clipboard.
- Segunda revisão geral (2026-11-22), correções aplicadas:
  - **Roda do mouse no touchpad**: volume, mídia, workspaces e bandeja agiam a cada evento; um gesto de touchpad (muitos deltas pequenos) pulava vários workspaces ou músicas, ou disparava o volume. Novo `widgets/WheelAccumulator.qml` converte os deltas em passos inteiros (120 = um clique da roda) e descarta a sobra ao inverter o sentido. Testado à parte: roda = 1 passo por clique; 30 deltas de -15 = 3 passos (antes 30).
  - **Anel da bateria no tema novo**: o `CircularProgressIcon` só redesenhava com a carga ou a cor do anel; o trilho cinza ficava com a cor do tema anterior ao trocar wallpaper ou modo claro/escuro. Agora redesenha quando `Theme.colMuted` muda.
  - **Calendário**: um timer de 1 s reatribuía `today` com o painel aberto, reavaliando as 42 células por segundo; agora atualiza ao abrir e logo após a meia-noite.
  - **Aviso de página de login do DNS**: só aparece (com a notificação) se a falta de internet durar 6 s, porque a conectividade fica "limited" por instantes enquanto qualquer rede conecta.
  - **Sliders** (`ThemedSlider`): anel de foco no handle ao navegar pelo teclado.
  - `Notifications.focusApplication` usa `focuswindow` quando o Hyprland não está em Lua, como os workspaces já faziam.
  - Indicador de Wi-Fi da barra usa `WifiControl.activeNetwork` em vez de repetir a busca do dispositivo e da rede.
  - Cheatsheet: rótulos para todas as ações de IPC do `shell.qml` (usados quando um bind não tem descrição).
  - Smoke test: 11 painéis sem erros de QML.
- DNS padrão para todas as redes, com exceções por rede (2026-11-22, pedido do usuário: um DNS para tudo, mas a Wi-Fi da faculdade, `WIFI-UNISAGRADO`, precisa do DNS da própria rede para abrir a página de login com o ID de universitário):
  - O DNS global do NetworkManager foi descartado: ele se sobrepõe a todas as conexões, não aceita exceção e pede senha a cada troca (`settings.modify.global-dns: auth`).
  - **Modelo**: `settings.json` → `dns.defaultMode` (`auto`, id de provedor ou `custom` com `defaultIpv4`/`defaultIpv6`); exceções por UUID da conexão (`{ name, mode, ipv4, ipv6 }`), desde 2026-11-22 em `dns-overrides.json` no diretório de estado. A escolha efetiva de uma rede é a exceção dela, ou então o padrão. Tudo é gravado no perfil de cada rede no NetworkManager, então continua valendo sem o shell.
  - **Seção DNS do Wi-Fi** (`modules/archmenu/DnsChoice.qml`, usado duas vezes): "All networks" (Automatic, Cloudflare, Quad9, Google, AdGuard, Custom…) e "This network · <nome>" (mesmas opções + "Use the default · <padrão>"). Embaixo, os servidores em uso.
  - **Aplicação**: trocar o padrão grava em todos os perfis Wi-Fi/Ethernet salvos sem exceção (`dns.sh profiles` + `set`/`reset <uuid>`; só o perfil ativo recebe `reapply`). Ao conectar numa rede (inclusive nova), o serviço compara o perfil com a escolha efetiva e corrige se precisar; tenta uma vez por escolha, para não repetir em loop se falhar. Com o padrão em "auto", uma rede sem exceção que já tenha DNS fixo (configurado antes ou à mão) vira exceção em vez de ser apagada. Foi o que aconteceu com `Desktop_F2017128` (Cloudflare).
  - **Página de login**: se a rede usa DNS fixo e o NetworkManager indica `Portal` ou `Limited` (`Networking.connectivity`), aparece um aviso na seção com o botão "Use this network's DNS here" (cria a exceção "auto" e aplica), e uma notificação com a ação "Use network DNS", uma vez por rede.
  - `DnsControl` é criado na inicialização (`shell.qml`), senão o singleton só existiria depois de abrir o Arch Menu e as redes novas não receberiam o padrão.
  - `Preferences.loaded` indica quando o `settings.json` terminou de carregar (leitura assíncrona; antes disso os valores são os padrões).
  - Testado: a escolha atual virou exceção sem alterar o NetworkManager; `set`/`reset` por UUID num perfil inativo (`MBUX 44411`) ida e volta. Não testado de ponta a ponta "All networks", porque `Eletronica Melao-5G` tem Cloudflare configurado à mão (somado ao DNS da rede) e trocar o padrão sobrescreveria isso, a menos que essa rede vire exceção antes. Validar na sessão: escolher o padrão e conectar na faculdade.
- Resumo da bateria e DNS no menu de Wi-Fi (2026-11-22):
  - **Resumo da bateria na barra** (`modules/BatterySummaryPopup.qml`): cartão que aparece após 400 ms de hover no anel da bateria, ou com foco do teclado, e some ao clicar (o clique abre o Arch Menu). Mostra porcentagem com barra, estado ("On battery", "Charging", "Fully charged"), tempo restante ou até carregar, consumo em W (`changeRate`), saúde (`healthPercentage` da bateria do notebook, quando suportado) e o perfil de energia. Usa só propriedades do UPower que já são acompanhadas: nenhum processo ou timer extra. Conferido por captura de tela (36 %, 3 h 11 min, 4,4 W, saúde 100 %, Balanced).
  - **DNS no menu de Wi-Fi** (primeira versão, só por rede; substituída no mesmo dia pelo padrão + exceções, ver acima): seção "DNS" abaixo de "Refresh networks", visível com uma rede conectada. O combo oferece "Automatic (from the network)", Cloudflare (1.1.1.1), Quad9 (9.9.9.9, bloqueia malware), Google (8.8.8.8), AdGuard (94.140.14.14, bloqueia anúncios) e "Custom…", que abre campos de IPv4 e IPv6 (opcional) com validação, mais Apply/Cancel. Mostra os servidores em uso e avisa que a configuração vale só para aquela rede.
    - `scripts/dns.sh` (`status` / `set <ipv4> <ipv6>` / `reset`) usa `nmcli connection modify` no perfil da conexão Wi-Fi ativa e aplica na hora com `nmcli device reapply` (sem desconectar; se for recusado, cai para `nmcli connection up`). DNS fixo liga `ignore-auto-dns` em IPv4 e IPv6, para o DNS do roteador não ser usado junto; o IPv6 só é alterado se o método não for `ignore`/`disabled`. "Automatic" limpa os servidores e desliga o `ignore-auto-dns`.
    - `services/DnsControl.qml` guarda provedores, modo atual (detectado comparando os servidores salvos), servidores em uso e erros; relê o estado ao expandir o Wi-Fi e ao trocar de rede.
    - Testado pelo terminal na rede atual: Cloudflare aplicado (o `/etc/resolv.conf` mudou e a resolução funcionou) e depois "reset", que devolveu exatamente o estado original. O usuário tem `settings.modify.system: yes` no NetworkManager, então não pede senha. Observação: com 4 servidores o glibc só usa os 3 primeiros (aviso do próprio NetworkManager no `resolv.conf`); não atrapalha.
    - Falta testar na sessão: trocar pelo combo, o modo Custom (campos, validação, Enter/Esc) e o Apply.
  - Smoke test: 11 painéis sem erros de QML.
- Ajustes pequenos (2026-11-22):
  - **Histórico do clipboard religa sozinho**: se o `wl-paste --watch` sair (por exemplo, ao reiniciar o Hyprland), o watcher é reiniciado após 2 s, com espera crescente até 30 s; um minuto rodando zera a espera. Antes o histórico parava sem aviso.
  - **Navegação por teclado no histórico de notificações**: cartões e cabeçalhos de grupo recebem foco (anel na cor de destaque). ↑/↓ andam entre eles sem dar a volta; Enter/Espaço abrem a notificação; Delete apaga e passa o foco para a vizinha; ←/→ (ou Enter) no cabeçalho recolhem/expandem o grupo; a lista rola até o item focado. A partir da lista, ↓ entra no primeiro grupo. Não testado com teclas reais (não há `wtype`/`ydotool` para simular).
  - **Bateria não se desloca ao carregar** (item da auditoria de 2026-10-16): o raio separado saiu da barra; ao carregar, o ícone dentro do anel vira `bolt` (e o anel fica verde). A primeira tentativa (raio sempre no layout, só invisível) deixava um buraco entre o microfone e o número fora do carregador; o usuário notou e foi trocada.
  - **`/proc` sem processos**: `SystemStats` lê `/proc/stat` e `/proc/meminfo` com `FileView` + `reload()` (encadeados pelo sinal `loaded`) em vez de rodar `cat` a cada amostra. O tempo ligado virou o serviço `services/Uptime.qml` (lido com `FileView` só quando o Arch Menu ou o menu de sessão abre), que substitui o `cat /proc/uptime` e a função de formatação duplicada nos dois. Testado à parte: `reload()` de um `FileView` em `/proc` traz valores novos de forma assíncrona; com `preload: false` o encadeamento não funcionou, por isso ficou o padrão.
  - Smoke test: 11 painéis sem erros de QML.
- Sugestões da revisão + novo wlogout (2026-11-19):
  - **Bluetooth nativo**: `services/BluetoothControl.qml` não usa mais `bluetoothctl` para listar dispositivos nem para conectar, desconectar, parear ou esquecer. Agora usa `Quickshell.Bluetooth` (`adapter.devices`, `connect()`, `disconnect()`, `pair()`, `forget()`, `trusted`), que atualiza por eventos; os timers de 15 s e 4 s e os processos `bluetoothctl devices` foram removidos. `devices` agora é uma lista de objetos `BluetoothDevice` (conectados → pareados → com nome → alfabético). O fim de cada operação é detectado por `state`/`pairing`/`paired`, com tempo limite (conectar 20 s, desconectar 10 s, parear 60 s com `cancelPair()`, esquecer 5 s). Depois de parear, o dispositivo é marcado como confiável. O `bluetoothctl` continua só no `BluetoothPairingAgent` (PIN/confirmação).
  - **Bluetooth: parear e conectar via `busctl` (2026-12-02; substitui `pair()`/`connect()` nativos acima)**. Causa do "não conecta pelo Arch Menu, mas conecta no blueman": o kernel guardava uma chave que o BlueZ não tinha, então `Pair()` sempre respondia `Already Paired` e o painel nunca chamava `Connect()`; o blueman chama `Connect()` direto. Desligar/ligar o rádio não limpa essa chave; `systemctl restart bluetooth` limpa (recarrega as chaves do disco). Agora: depois de parear o painel conecta; com `Already Paired`/`Already Exists` ele tenta conectar mesmo assim e avisa se o pareamento não ficou salvo; `busy` tenta de novo uma vez após 2 s; a mensagem mostra o motivo real e o erro cru vai para o log (`[Bluetooth] Pair ... failed`). Os métodos nativos escondem o erro, desistem em 25 s com o BlueZ ainda pareando, e `connect()` não faz nada logo após parear (o link já está ativo, sem perfil de áudio). Ligar o Bluetooth com o painel aberto passou a iniciar a busca. Lógica testada com `busctl` falso; com o fone real falta validar.
  - **Bluetooth bloqueado pelo rfkill**: nesse estado o BlueZ não expõe nenhum adaptador, e antes o botão de ligar não fazia nada (só tentava `rfkill unblock` se o adaptador existisse com estado `Blocked`). Agora a ausência de adaptador conta como bloqueado; depois do `rfkill unblock`, o adaptador é ligado assim que aparece (`enableWhenReady`). Não testado: o Bluetooth desta máquina estava bloqueado e não foi desbloqueado durante a revisão.
  - **Senhas fora do histórico do clipboard**: `scripts/clipboard-capture.py` consulta `wl-paste --list-types` e ignora o conteúdo marcado com `x-kde-passwordManagerHint` (KeePassXC, Bitwarden e apps KDE). Testado com um `wl-paste` falso: senha ignorada, texto comum aceito, conteúdo grande ignorado.
  - **Seletor de navegador**: se o `profiles.ini` não for lido, aparece um item "Firefox" simples, para o link não se perder.
  - **Microfone da gravação**: se o microfone salvo não existir, o combo o mostra como "(unavailable)" e a gravação usa `default_input`, com aviso na mensagem.
  - **Bandeja**: menu ancorado no ícone clicado; itens só com menu (`onlyMenu`) abrem o menu no clique esquerdo; clique do meio chama `secondaryActivate()`; roda do mouse chama `scroll()` (acumulando deltas de touchpad); teclado com Tab, Enter/Espaço e Menu/Shift+F10; o fallback de texto mostra só a inicial.
  - **OSDs** de volume e brilho aparecem no monitor focado.
  - **Pasta de wallpapers**: `~` é expandido.
  - **Wlogout redesenhado**: cartão flutuante no estilo do launcher (raio 26, `colBg`, borda sutil, entrada com fade/escala), só no monitor onde foi aberto (`WindowControl.logoutMonitor`); os outros monitores ficam apenas escurecidos (scrim 50 %). Cabeçalho com ícone, "Session" e `usuário · tempo ligado`; blocos com ícones Material (`lock`, `logout`, `bedtime`, `mode_standby`, `power_settings_new`, `restart_alt`), a tecla de atalho visível no canto, e cores de erro em Logout/Shutdown/Reboot (`LogoutButton.danger`); rodapé com as dicas de teclado. Setas circulam entre os blocos. Removidos os PNGs de `widgets/icons/`, as propriedades de cor do `WLogout` e os tokens `colWlogout*` do `Theme.qml`. Conferido por captura de tela.
  - Smoke test: 11 painéis sem erros de QML. Validar na sessão: conectar/desconectar/parear/esquecer pelo menu, ligar o Bluetooth bloqueado, menu da bandeja e o wlogout com mouse e teclado.
- Revisão completa do projeto (2026-11-19), correções aplicadas; smoke test passou e uma notificação com anexo quebrado não gerou erro de QML:
  - **Atalho "Clipboard" da aba Shortcuts** quebrava com `ReferenceError: Hyprland is not defined`: `modules/archmenu/ShortcutsPage.qml` usava `Hyprland.focusedMonitor` sem importar `Quickshell.Hyprland` (confirmado com um QML de teste isolado). Import adicionado; removidos os imports sem uso (Bluetooth, Networking, Pipewire) desse arquivo.
  - **Launcher abria o app errado** se Enter fosse pressionado menos de 80 ms depois de digitar: os resultados ainda eram da busca anterior (debounce). `launchSelected()` agora aplica a busca pendente antes de abrir.
  - **Popups de notificação**: com mais de 5 popups, apareciam os 5 *mais antigos* e os novos ficavam escondidos (um aviso sem timeout bloqueava a fila). Agora aparecem os 5 mais recentes (`slice(-5)`). Uma imagem anexada que falhava ao carregar escondia o ícone do app em vez da caixa da imagem; agora some a caixa da imagem.
  - **Cartão Bluetooth do Arch Menu** mostrava "On" mesmo com fone conectado: lia a lista do `bluetoothctl`, que só é atualizada com os detalhes expandidos. `BluetoothControl.connectedCount` usa a API nativa (`Bluetooth.devices`), igual ao indicador da barra.
  - Textos em português que sobraram: "dispositivo" (nome acessível do Bluetooth na barra) → "device"; comentários "Fontes" e "Camada 3" traduzidos.
  - `WallpaperManager` chamava `~/.config/quickshell/scripts/apply_colors.sh` com caminho fixo; agora usa `Quickshell.shellPath(...)`.
- Segunda rodada da revisão (2026-11-19), decidida pelo usuário:
  - **X do popup só arquiva** (decisão do usuário): `Notifications.archive(id)` tira o popup da tela e marca a notificação como lida, mas ela continua viva no centro (ações e clique funcionam). Notificações transientes, que não têm histórico, expiram. O X dentro do centro continua removendo; clique direito/do meio no popup continua dispensando (remove).
  - Removidos `modules/Brightness.qml` (módulo de barra sem uso; o serviço `services/Brightness.qml` continua) e `scripts/copy_clipboard_image.sh` (nada o chamava). Antes de apagar, procurei referências em `~/.config`, `~/.local/share/applications` e `~/dotfiles`; o histórico do git em `~/dotfiles` guarda as versões antigas.
  - OSDs de volume e brilho usam nomes do Material Symbols (`volume_up/down/off`, `brightness_high/medium/low`) em vez de glifos da Nerd Font desenhados com a fonte Material. `Volume.icon` (glifos Nerd) e `barWindow` (sem uso) foram removidos.
  - Relógio da barra: o timer dispara logo após a virada de cada minuto, em vez de a cada 15 s (antes podia atrasar até 15 s).
  - Bateria na barra: o número e o raio usam `colOnHighlightContainer` quando o grupo está destacado, como os outros ícones; removido o `hovered` sem uso.
  - Histórico de notificações: o estado expandido dos grupos fica em `expandedApps` (por nome do app), pois o modelo é recriado a cada notificação e os grupos se fechavam sozinhos; removido `reuseItems`.
  - `scripts/smoke-test.sh` agora também abre o seletor de navegador e o do Google Drive (11 painéis; `gdrive.sh list` só lê).
  - Botões feitos à mão trocados pelos componentes compartilhados: Decline/Confirm/Send/Cancel/Forget do Bluetooth e Cancel do Wi-Fi → `LabelButton`; "Scan for devices", "Show all networks" e "Refresh networks" → `ActionButton`; seta de conectar do Wi-Fi → `IconButton`. Novo `WifiControl.cancelPassword()` (também limpa `pendingNetwork`). Os switches dos cabeçalhos Wi-Fi/Bluetooth continuam locais.
  - Imports sem uso removidos de `ArchMenu.qml` e das páginas em `modules/archmenu/`.
  - Indentação corrigida (só espaços; conferido com `diff -w`) em `ArchMenu`, `Workspaces`, `NotificationPopups`, `BluetoothPanel`, `WifiPanel`, `KeybindCheatsheet`, `SystemUsagePopup`, `SidebarCalendar`, `ApplicationLauncher` e `PowerProfiles` (este estava com 2 espaços).
  - Textos: o nome sugerido para a primeira conta do Google Drive passou de "pessoal" para "personal"; o contador do cheatsheet dizia "atalhos · Esc para fechar" e agora diz "shortcuts · Esc to close".
  - Verificado: o smoke test passou com 11 painéis e sem erros de QML; o OSD de volume aparece com o ícone Material (captura de tela). Ainda falta conferir na sessão o X do popup e os botões novos dos painéis Wi-Fi/Bluetooth.
- Interação com notificações (2026-11-10):
  - **Hover**: o tempo do popup pausa enquanto o mouse está em cima; ao sair, o popup ainda fica 3 s (`hoverGraceMs`) em vez de retomar a duração inteira. O cartão clareia levemente no hover.
  - **Clique no corpo** (popup ou centro): `Notifications.activate(id)` invoca a ação `default` (a que os apps usam para "clicar na notificação") e traz a janela do app para frente (`hl.dsp.focus({ window = "address:…" })`, troca de workspace se preciso), casando `desktopEntry`/`appName` com o `appId`/classe da janela. Sem janela aberta, executa o `DesktopEntry` (apps na bandeja costumam reaparecer). No centro, o painel fecha em seguida. Clique direito ou do meio no popup dispensa.
  - **Ações**: a ação `default` não vira mais botão; os demais botões continuam.
  - **Persistência**: antes, ao expirar o popup o shell fechava a notificação (`expire()`), então no centro ela perdia as ações e o clique ("click here to restart" não fazia nada). Agora o servidor anuncia `persistenceSupported`, o popup apenas sai da tela e a notificação continua viva no centro até ser removida, limpa, fechada pelo app ou empurrada para fora do limite de 50. Notificações transientes continuam expirando de verdade.
  - Verificado via IPC temporário: após o popup expirar a notificação segue ativa com as ações; o clique entregou `default` ao remetente (`notify-send -A`) e a notificação fechou; sem ação, o clique focou o Firefox em outro workspace. Hover e clique real com o mouse ficam para validação manual.
- Popups de notificação sem barra de rolagem (2026-11-07): o `Flickable` da pilha de popups (`widgets/NotificationPopups.qml`) exibia uma `ThemeScrollBar` única ao lado de todos os cartões; agora a barra fica sempre desligada (`ScrollBar.AlwaysOff`) e a roda do mouse ainda rola caso uma tela muito baixa corte a pilha. Verificado por captura com três popups.
- Ícone do app vs. imagem anexada nas notificações (2026-11-07): o Quickshell entrega tanto o parâmetro `app_icon` quanto o hint `image-path` como `image = "image://icon/<nome ou caminho>"`, e o `appIcon` só vem de `desktop-entry`; por isso o ícone de muitos apps aparecia como prévia grande (como um anexo) e o grupo do histórico ficava sem ícone. `services/Notifications.qml` ganhou `iconNameOf`, `iconSourceOf` e `attachmentOf`: nomes de tema e arquivos dentro de pastas `icons`/`pixmaps` são ícones; outros arquivos e `image-data` continuam sendo imagens. Ícones que o tema não possui (o provider devolve uma imagem em branco) caem no sino. Verificado por captura de tela: ícone por nome, por caminho, ícone ausente e imagem real. O histórico guarda o ícone normalizado e o cabeçalho do grupo o mostra.
- Revisão pós-testes (2026-11-07):
  - **Enter como clique**: o Qt só ativa botões com Space. `IconButton`, `LabelButton`, `ActionButton`, `SegmentedTabButton` e `PreferenceSwitch` agora tratam Enter/Return como clique (emitem `clicked()`/`toggled()`), e `ThemedComboBox` abre a lista com Enter. Itens personalizados (linhas de Wi-Fi/Bluetooth, módulos da barra) já tratavam Enter. Não foi possível exercitar teclas pela automação; confirmar na sessão.
  - **Aba pedida por IPC**: `ArchMenu.openMenu()` sempre voltava para Alerts e ignorava `Notifications.centerRequestedTab`, então `toggleShortcutHub` e `toggleVolumeMixer` abriam a aba errada. Agora usa a aba solicitada (verificado por captura de tela: o Mixer abre no Mixer).
  - **Modo claro "invertido"**: a causa estava nos aplicativos, não no shell. (1) Kitty: o template usava cores pastel (`*_fixed_dim`, `*_container`) nos slots ANSI 5, 6, 9–14 e `surface_variant` no 8, ilegíveis sobre fundo claro; agora o ramo claro (`<* if {{ is_dark_mode }} *>`) usa os tons escuros `on_*` e `outline`. (2) Neovim: `*_fixed_dim` vira `on_*_fixed_variant` no claro. (3) Firefox/Pywalfox guarda seu próprio modo; `apply_colors.sh` agora roda `pywalfox <modo>` antes do `update` (a barra do Firefox ficava escura no tema claro). O shell em si foi conferido por captura de tela nos dois modos. Pendente: Zed e VS Code usam variantes `.dark`/`.light` próprias e não foram revisados; o contraste do kitty claro precisa de olhar humano.
  - **Teste de notificações**: `scripts/notify-test.sh` envia cenários repetíveis (básico, urgências, timeouts, texto longo, unicode, ícones, imagem, ações, progresso em lugar, agrupamento, vários apps, transiente e Não Perturbe). O servidor anuncia só `body`, `actions` e `icon-static`: sem `body-markup`, sem hyperlinks, sem persistência e sem resposta inline. A dica `value` (barra de progresso) não é desenhada.
- Dolphin com modo invertido (2026-11-07): o wrapper do `kde-material-you-colors` decide `-d`/`-l` lendo `gsettings color-scheme`, mas o `apply_colors.sh` o executava antes do hook do GTK, que é quem atualiza esse valor; por isso o KDE/Qt ficava sempre um modo atrás. Agora o hook do GTK roda antes (passo 4), o script exporta `QS_COLOR_MODE` e o wrapper (`~/.config/matugen/templates/kde/kde-material-you-colors-wrapper.sh`) usa essa variável quando existe. Verificado em escuro → claro → escuro: `kdeglobals` e o esquema `MaterialYouDark`/`MaterialYouLight` acompanham o modo.
- Gravação de tela (2026-11-06): `services/ScreenRecorder.qml` usa o `gpu-screen-recorder` (codificação na GPU via VAAPI; testado em AMD com h264 + opus). Modos: os dois passam pelo portal (`-w portal`), para que as regras `no_screen_share` do Hyprland valham (popups de notificação ficam fora do vídeo; a captura KMS direta as gravaria). **Screen** usa `-restore-portal-session yes`, então o monitor só é escolhido na primeira gravação; **Window** abre o seletor do `xdg-desktop-portal-hyprland` toda vez para escolher uma janela ou monitor (no Wayland o programa não escolhe janelas sozinho). (Corrigido em 2026-11-19: a versão anterior deste trecho descrevia `-w <monitor>` direto, que não é mais o comportamento do código.) Áudio: switch de áudio do sistema (`default_output`) e seletor de microfone (nenhum, padrão ou qualquer entrada do PipeWire); as fontes escolhidas são mescladas em uma única faixa (`-a "a|b"`). Saída em `~/Videos/Recording_AAAA-MM-DD_HH-MM-SS.mp4` (pasta configurável em `recorder.directory`). Parar envia SIGINT para finalizar o arquivo. Interface: cartão "Screen recording" na aba Atalhos do Arch Menu (`modules/archmenu/RecorderCard.qml`), indicador vermelho com tempo na barra enquanto grava (`modules/RecordingIndicator.qml`; clique para parar) e IPC `qs ipc call shell toggleScreenRecording` (pronto para keybind). Pacote `gpu-screen-recorder` adicionado ao `install.sh` (o `install_fedora.sh` não foi alterado). Preferências em `settings.json` → `recorder` (`captureMode`, `microphone`, `systemAudio`, `directory`). Primeira chamada com o singleton ainda sem verificar a dependência fica na fila até o `which` terminar. O contador só começa quando o `gpu-screen-recorder` passa a emitir `update fps` no stderr (ou seja, depois de escolher a janela no portal); até lá o estado é `starting` ("Pick a window or monitor in the dialog…") e o botão vira "Cancel". Cancelar antes da captura envia SIGKILL (o SIGINT não é tratado enquanto o portal espera), apaga o arquivo vazio e fecha o seletor (`pkill -x hyprland-share-`; não usar `pkill -f`, que casa com a própria linha de comando de quem chama). Fechar o seletor sem escolher também resulta em "Recording cancelled.", sem notificação de erro. Fora do escopo por enquanto: modo replay, keybinds e escolha de qualidade/codec na interface.
- Modo claro (2026-11-06): `settings.json` ganhou `theme.mode` (`"dark"` por padrão ou `"light"`). A aba Configurações tem o switch "Light mode" e há o IPC `qs ipc call shell toggleColorMode`; ambos chamam `WallpaperManager.setColorMode()`, que grava a preferência e roda `scripts/apply_colors.sh <wallpaper> <modo>` para o wallpaper atual (o script resolve o symlink `.current-wallpaper.png` para não apontá-lo para si mesmo). Matugen, GTK (`prefer-light` + `adw-gtk3-light`), KDE e os demais hooks seguem o modo. Testado: `surface` muda de `#18120c` para `#fff8f4` e volta. Falta olhar os menus no tema claro (contraste de textos secundários, bordas e sombras). Os textos brancos sobre miniaturas (`widgets/Wallpaper.qml`, `widgets/Wallhaven.qml`) ficam sobre um fundo escuro translúcido e funcionam nos dois modos.
- Tamanhos de ícones (2026-11-06): `Theme.iconSizeXs/Sm/Md/Lg/Xl/Hero` (16/18/20/22/24/32) substituem os tamanhos literais de Material Symbols (`font.pixelSize` de ícones e `iconSize:`); tamanhos de 17 e 19 foram para 18, 21 para 20, 23 para 22, 25 para 24 e 30/34 para 32. `IconButton` usa `iconSizeSm` por padrão (antes 19).
- Limpeza (2026-11-06): removidos tokens do `Theme.qml` sem uso (`motionResize`, `motionSlow`, `durPopup*`, `separator*`, `batteryTextSize`, `osdAnimationDuration`, `wlogout*`), `Media.raisePlayer`, `Media.albumArtist`, `Notifications.unreadCount` e as margens visuais do `RoundCorner`; comentários em bloco decorativos do `Brightness.qml`, `Bar.qml` e dos painéis do Arch Menu viraram comentários de linha.
- Revisão geral (2026-11-06): removidos arquivos sem referência (`modules/BatteryMenu.qml`, `modules/NotificationCenter.qml`, `modules/AudioMenu.qml`, `modules/PopupDismissBehavior.qml`, `widgets/MenuWrapper.qml`, `widgets/PopupMotion.qml`; ~1.400 linhas). Novo `widgets/ThemedComboBox.qml` (usado pelo Mixer) e `Theme.alpha(cor, opacidade)`, que substituiu ~78 usos repetidos de `Qt.rgba(r, g, b, a)`. Novos tokens: `fontSizeCaption` (11), `radiusSmall` (6) e `controlMinSize` (32). Textos de 9–12 px, raios 6–16 e `spacing`/`margins` de 4/8/12/16 foram trocados pelos tokens em `modules/` e `widgets/`; botões de ícone abaixo de 32 px foram elevados para `controlMinSize`. `PreferenceSwitch` e `SystemStatus` ganharam anel de foco e cursor de mão; o cheatsheet de atalhos deixou de gerar warnings (loop de binding em `FocusDismissBehavior` e `toplevel.activate()` → `toplevel.wayland.activate()`). Validar visualmente cantos, tamanhos de texto e botões nos menus.
- Sliders (2026-11-06): `widgets/ThemedSlider.qml` não definia tamanho implícito (fundo e handle são `Rectangle` sem `implicitHeight`), então todo slider tinha altura 0 e ignorava o mouse (mixer, menu de áudio e duração dos avisos). Agora tem `implicitHeight` de 28 px e `implicitWidth` de 160 px. Validar o arrasto com o mouse e se o espaçamento dos menus continua adequado.
- Novo IPC `qs ipc call shell toggleVolumeMixer` abre o painel direto na aba Mixer (pode receber um keybind).
- Arch Menu dividido (2026-11-06): validar manualmente, na sessão, expandir/recolher Wi-Fi e Bluetooth, escanear, conectar, parear, esquecer dispositivo e digitar senha de Wi-Fi. O painel abre sem erros de QML no log, mas essas interações ainda não foram exercitadas.

- Notificações: serviço, pop-ups, centro, indicador e IPC estão implementados. `notify-send` foi validado e o usuário confirmou que viu o pop-up. Ainda vale validar manualmente imagens, ações, urgências, timeouts, Não Perturbe, arquivar/remover, limpeza, reload e múltiplos monitores.
- Visual: conferir contraste com diferentes paletas Matugen e recorte/rolagem em resoluções baixas e em mais de um monitor. A recarga automática foi observada; a validação física depende de abrir os menus nessas condições.
- Painel unificado: revisar expansão de Wi-Fi/Bluetooth, navegação por teclado, estados indisponíveis e erros em telas menores.
- Mixer do Arch Menu: seleção de dispositivos, volume de saída e mute do microfone estão implementados; o usuário confirmou o botão de microfone na barra e o fallback dos dispositivos em 2026-10-26. Streams por aplicativo estão implementadas; ainda falta validar visualmente suas linhas e testar mute/volume no menu.
- Wi-Fi e Bluetooth: detalhes seguem recolhidos até abrir; redes Wi-Fi ficam ordenadas por conexão, salvas e intensidade. Bluetooth inicia descoberta temporária ao abrir os detalhes, encerra ao recolher/fechar e ordena conectados, pareados e disponíveis, priorizando nomes legíveis. O botão agora detecta estado `Blocked` e tenta `rfkill unblock bluetooth` antes de ligar o adaptador. Requer `rfkill` além do `bluetoothctl` já listado; confirmar o comportamento na sessão, pois rfkill pode exigir permissões do sistema.
- Screenshot: seleção de região e janela via `hyprshot --freeze`; em 2026-10-26, o usuário confirmou que o fluxo funciona também em jogo fullscreen. O Quickshell deixa a seleção/salvamento/clipboard a cargo do utilitário externo.
- MPRIS/Spotifast: o serviço agora permite o player Spotifast pela identidade, entrada desktop ou nome de barramento MPRIS. Falta validar metadados, artwork, volume e comandos durante uma sessão ativa; a inspeção atual não conseguiu acessar o barramento D-Bus da sessão.
- Cheatsheet de atalhos: primeira versão implementada com `SUPER+H`; consulta `hyprctl binds -j` somente ao abrir, categoriza os atalhos e oferece busca por teclado, seleção da lista e fechamento por `Esc`. As binds ativas atuais receberam descrições curtas com categoria; novas binds devem seguir esse padrão. Falta validar o painel visualmente na sessão.
- Idioma: a UI, os logs, os comentários do código e as descrições dos atalhos do Hyprland passaram a ser **todos em inglês** (2026-11-06). Este diário continua em português por decisão do usuário. Novos textos de UI devem ser escritos em inglês.

### Ideias ainda em aberto
0. **Calendário com eventos (planejado, 2026-11-11; adiado pelo usuário)**, em fases: (1) unificar os calendários — feito; (2) eventos locais: criar, editar e marcar dias no calendário do Arch Menu; (3) por último, integrar contas externas (Gmail/Google via CalDAV; Proton parece oferecer só link `.ics` de leitura — confirmar).
   - Referência end-4 (`~/Downloads/end-4-dotfiles`, commit `cb1c428b`): não tem eventos nem integração de calendário. O calendário dele é só a grade do mês; ao lado há uma lista de tarefas separada (`services/Todo.qml` + `modules/ii/sidebarRight/todo/`): itens com texto e "feito", sem data/lembrete, salvos em `~/.local/state/quickshell/user/todo.json` via `FileView`, abas Unfinished/Done e tecla **N**/botão flutuante para adicionar.
   - Aproveitar do end-4: roda do mouse e Page Up/Down trocam o mês; clicar no título volta ao mês atual (com "•" quando fora dele) — feito em 2026-11-22; serviço com `FileView` em `~/.local/state/quickshell/`.
   - Proposta: guardar eventos num `.ics` local (formato que Google e Proton importam/exportam), facilitando a fase 3.
   - Perguntas em aberto para retomar: (a) clicar num dia abre a lista abaixo do calendário ou uma janela separada? (b) eventos só de dia inteiro ou com horário? (c) lembrete por notificação? (d) também uma lista de tarefas como a do end-4?

1. **Central de atalhos:** implementada e confirmada em uso; ações no ArchMenu e binds `SUPER+O`/`SUPER+N` funcionando.
2. **Busca ampliada no launcher:** calculadora e comandos (`>`) feitos em 2026-11-22; busca de arquivos continua em aberto (exige indexação).
3. **Resumo de bateria/energia na barra:** implementado em 2026-11-22 como cartão de hover no anel da bateria.
4. **Perfis de contexto:** feitos em 2026-11-22 (Focus, Gaming, Battery; alternância manual, sem wallpaper). Automações ficam para depois.
5. **Tela de configurações da shell:** controles da barra, ranking por uso no launcher e pasta de wallpapers estão implementados. Próximos candidatos: preferências adicionais do launcher e opções que ainda estejam fixas; defaults seguros para instalação nova. A revisão de telas menores fica para depois, conforme preferência do usuário.
6. **Gravação de tela:** escolher ferramenta e formatos antes de fechar dependências.
7. **DNS manual IPv4/IPv6 no menu de rede:** implementado em 2026-11-22 (provedores, manual e automático; ver "Em validação").

## Recomendações inspiradas no end-4

A referência é a cópia local em `~/Downloads/end-4-dotfiles`, especialmente `dots/.config/quickshell/ii/modules/waffle`. Essas ideias são recomendações para avaliar; não significam autorização automática para implementar cada feature.

### Prioridade recomendada

1. **Prévia de janelas sob demanda:** implementada nos números dos workspaces: após 450 ms de hover, mostra ao vivo a janela representativa daquele workspace e fecha ao sair do número. Workspaces vazios não iniciam captura; a captura ao vivo existe somente enquanto a prévia está carregada. Se o compositor não fornecer o protocolo de exportação de toplevel do Hyprland, mostra uma mensagem de indisponibilidade. Referências locais: `modules/Workspaces.qml` e `modules/WindowPreview.qml`; no end-4: `modules/waffle/bar/tasks/TaskAppButton.qml` e `TaskPreview.qml`.
2. **Unificar componentes visuais duplicados:** rodada ampla concluída para controles recorrentes: `IconButton` cobre controles de ícone em menus, `LabelButton` cobre ações curtas de texto, `ThemedTextField` cobre campos de busca/entrada, `ThemedSlider` padroniza sliders de áudio e `ThemeScrollBar` agora é usado pelas listas roláveis. Controles compostos e visualmente específicos permanecem locais. Referências: `modules/waffle/looks/WButton.qml`, `WTextField.qml`, `WScrollBar.qml`.
3. **Coordenar animação de saída com lazy loading:** implementado nos overlays Launcher, Clipboard, Wallpaper e Wallhaven. `PopupLoadState` mantém cada janela e seu `LazyLoader` ativos por 40 ms além da animação de 400 ms; o conteúdo perde foco/interação assim que o fechamento começa. Outros pop-ups sem animação de saída não precisam de retenção adicional.

### Ideias condicionais

- **Toggles configuráveis e paginados:** o end-4 permite escolher e ordenar toggles e os distribui em páginas. Vale considerar se a lista fixa crescer ou se houver pedido de personalização; acrescenta UI e estado persistente, então não é necessário para o painel atual. Referência: `actionCenter/mainPage/MainPageBodyToggles.qml`.
- **Busca por categorias e painel de detalhes no launcher:** o end-4 apresenta resultados por categoria, limita resultados e mostra uma prévia. A busca atual do shell já tem ranking aproximado e por uso, adequado para uma lista somente de apps. Categorias para ações/arquivos só fazem sentido junto com a busca ampliada.
- **Ações contextuais e prévias de tarefas:** abrir, alternar, fechar e fixar apps pode crescer a partir do módulo da aplicação focada, se houver interesse em uma taskbar mais completa.

### O que não copiar sem motivo

- Não substituir Material 3/Matugen por Acrylic/Fluent; são identidades visuais diferentes.
- Não separar o painel unificado em laterais independentes só por parecer com o end-4; o painel único foi uma escolha deliberada.
- Não adicionar pages, preferências ou serviços em segundo plano sem uma necessidade percebida.
- Capturas e prévias de janela têm custo; usar temporizadores, limitar quantidade e ativar somente sob interação.

## Avaliação do Hyprperk

Referência consultada: cópia local `~/Downloads/hyprperks-dotfiles-main/v0.56.0/dotfiles`. Esta avaliação é uma leitura estática; não implica copiar a configuração ou suas dependências.

### Padrões que valem considerar

- **Separar estado e operações da interface:** serviços menores para Wi-Fi, Bluetooth e ações de sessão podem reduzir a responsabilidade de `modules/ArchMenu.qml`. O menu deve continuar sendo dono da apresentação; os serviços cuidam de comandos, estados, erros e concorrência.
- **Evitar comandos duplicados:** antes de iniciar um processo de rede/dispositivo, verificar se já existe operação equivalente em andamento. Expor estados como `scanning`, `connecting` e `toggling` também permite feedback claro na UI.
- **Criar processos de comando sob demanda e destruí-los ao terminar:** o padrão de callback do Hyprperk pode ser útil para operações com vários comandos ou que precisem recolher stdout/stderr. Aplicar só onde simplifica o fluxo; processos fixos existentes não precisam ser reescritos sem benefício demonstrado.
- **Manter coleções estáveis quando a UI depende delas:** atualizar/adicionar/remover itens em listas tipadas pode evitar reconstruções desnecessárias e facilitar seleção/foco em listas de redes e dispositivos.
- **Configuração editável em JSON:** `FileView` + `JsonAdapter` é uma opção para preferências que realmente devam ser ajustáveis pelo usuário, como módulos da barra ou comportamento de painéis. Só introduzir junto com uma necessidade concreta e defaults seguros.
- **Unificar o ciclo de vida dos pop-ups:** o padrão `PopupHandle` + `LazyLoader` pode orientar a centralização de abertura, fechamento, foco e animação. O shell já usa carregamento sob demanda; avaliar isso ao corrigir diferenças repetidas entre menus, sem migrar todos de uma vez.
- **Reutilizar widgets recorrentes:** continuar consolidando botões, sliders, cartões e scrollbars em componentes compartilhados quando houver repetição real. O projeto já possui essa base.

### Padrões que não valem copiar como padrão geral

- **Timer de 1 s para forçar o redesenho dos cantos:** o código do Hyprperk identifica isso como workaround de renderização. Só usar se o defeito aparecer reproduzivelmente no arredondamento deste shell.
- **Polling permanente de métricas:** o `SystemState.qml` mantém processos de CPU, memória, temperatura e rede ativos e os repete a cada 5 s. Isso não combina com a preferência do projeto por consultas sob demanda/eventos; manter métricas detalhadas limitadas ao painel aberto ou a um intervalo justificado.
- **Vários `nohup`/processos em background no fluxo de wallpaper:** podem criar concorrência entre geração Matugen e hooks de GTK/KDE/Quickshell. Preservar uma sequência observável e registrar falhas é preferível neste projeto.
- **Replicar a estrutura de configuração inteira do Hyprperk:** é ampla e adicionaria manutenção sem uma necessidade equivalente; trazer apenas os pontos de configuração que forem solicitados.
- **Copiar a identidade visual Fluent/Acrylic:** manter Material 3/Matugen como identidade do shell.

### KDE e Matugen

- A cópia do Hyprperk consultada usa `qt6ct` com um arquivo de cores gerado pelo Matugen e configura `Papirus-Dark` como tema de ícones; isso não demonstra recoloração dinâmica dos ícones Papirus pelo Matugen.
- O pacote local `kde-material-you-colors` fixa o destino em `~/.config/kdeglobals` (`settings.py`, `KDE_GLOBALS = HOME + "/.config/kdeglobals"`). Não foi encontrada opção de saída no wrapper atual. A organização em `~/.config/kde/kdeglobals` permanece uma decisão em aberto; um link em `~/.config/kdeglobals` é a compatibilidade sugerida, mas ainda não foi aplicado.

## Refinamento visual já concluído

- `Theme.qml` tem escala semântica de superfícies, bordas, espaçamento, raios, movimento e estados interativos.
- Há componentes compartilhados para cartões, botões de ícone e texto, abas segmentadas, campos de texto, sliders, scrollbars, foco/dismiss e animação.
- `widgets/ActionButton.qml` é compartilhado entre Wallpaper e Wallhaven para manter estilo e foco consistentes.
- Notificações animam expansão e entrada/remoção de grupos.
- O grupo da direita da barra ganha fundo colorido no hover, foco e painel aberto, sem borda luminosa.
- O calendário é ancorado no rodapé e seu recolhimento afeta a área própria; a lista ocupa a região rolável.
- Painel ajusta largura em telas estreitas; listas Wi-Fi/Bluetooth têm altura limitada, rolagem interna e foco trazido à vista.
- Menus Wallpaper, Clipboard e Wallhaven usam o Application Launcher como referência visual, mantendo área extra nas grades de imagem.
- Contraste e layout em múltiplas resoluções/monitores ainda precisam de inspeção manual.

Diretrizes visuais:

- Preferir cores semânticas Material 3 em vez de compor todos os níveis por transparência sobre texto.
- Reservar destaque para seleção, foco e ações principais.
- Manter animações curtas e funcionais; não animar valores que reposicionem controles sem necessidade.
- Usar tokens compartilhados para padrões repetidos, sem transformar cada espaçamento isolado em token.

## Auditoria técnica e eficiência

Leituras estáticas anteriores não foram medições de CPU/RAM. Os itens abaixo são hipóteses de manutenção, não problemas confirmados:

### Revisão atual — 2026-10-16

- **(Resolvido em 2026-11-22)** **Bateria pode deslocar o ícone ao carregar:** `modules/Battery.qml` mostra o raio somente durante o carregamento e o `Row` é centralizado pela largura dinâmica. Reservar sempre o espaço do raio (ou removê-lo) para evitar que percentual e anel mudem de posição entre os estados.
- **Barra em telas estreitas:** `modules/Bar.qml` reduz alguns elementos por faixas de largura, mas mantém grupos ancorados em posições fixas. Validar especialmente telas abaixo dos limites de 1000 px e conferir colisões entre workspaces, status, relógio e bandeja; ajustar o layout se houver sobreposição.
- **Código sem uso aparente:** `Battery.qml` atualiza `hovered`, mas nenhum comportamento consulta esse estado; `Theme.qml` declara `batteryTextSize`, sem uso aparente após a mudança visual. Confirmar com busca global e remover ou reutilizar esses itens na próxima limpeza.

Esses pontos foram identificados por leitura estática; não foram reproduzidos em execução nesta revisão.

1. **Múltiplos monitores/resolução baixa:** validar colisões entre grupos da barra, bandeja e pop-ups na menor tela; depois ajustar limites e posicionamento com evidência.
2. **Separação do Arch Menu:** concluída em 2026-11-06 (validação manual pendente). A UI foi dividida em `modules/archmenu/` (`WifiPanel`, `BluetoothPanel`, `MixerPage`, `ShortcutsPage`, `SettingsPage`; cada um recebe o menu por `required property var menu`). A lógica foi para os singletons `services/BluetoothControl.qml` (estado, `bluetoothctl`, timers de escaneamento/polling, pareamento) e `services/WifiControl.qml` (API nativa `Quickshell.Networking`, escaneamento, senha). Os dois serviços fecham o painel do outro ao expandir. `modules/ArchMenu.qml` caiu de 3.281 para ~900 linhas. Não criar `qmldir` em `modules/` ou `widgets/`: com `qmldir` só os tipos listados ficam visíveis, e o import de diretório atual já funciona.
3. **Tokens e componentes comuns:** centralizar apenas padrões recorrentes quando os arquivos forem editados.
4. **Wallhaven:** o cache de páginas existe enquanto o seletor está aberto e é limpo ao fechar ou iniciar outra busca; limitar mais só se sessões longas mostrarem consumo relevante.
5. **API nativa de rede/Bluetooth:** avaliar somente se reduzir parsing/polling sem perder cobertura funcional.
6. **OSDs:** extrair layout comum se houver mudanças futuras; ganho é de manutenção, não de performance.
7. **Power profiles:** polling anterior de 30 s era baixo; API nativa pode ser avaliada se representar bem estado indisponível.
8. **Launcher:** inventário anterior encontrou cerca de 92 arquivos `.desktop`; busca em lista e `ListView` não justificam reescrita em C++ sem medição.
9. **Métricas de CPU/memória:** consultas a `/proc/stat` e `/proc/meminfo` a cada 5 s não eram prioridade na auditoria estática.
10. **Brilho:** registros de auditoria antigos mencionavam polling sysfs a cada 200 ms. Estado posterior priorizou IPC/detecção sob uso; não reintroduzir polling sem medir e revisar o comportamento atual.
11. **Wlogout:** `widgets/WLogout.qml` é o único componente; o modo standalone e os arquivos de compatibilidade (`Wlogout.qml`, `WlogoutShell.qml`, `WlogoutOverlay.qml`, `WlogoutButtons.qml`) foram removidos em 2026-11-06. As cores vêm de `Theme.qml`. Redesenhado em 2026-11-19 (cartão no estilo do launcher, ícones Material, sem PNGs).
12. **Scripts/cores:** scripts do shell estão dentro do projeto; Matugen, wrappers Qt/KDE e outras ferramentas de sistema continuam dependências externas. Não confundir script do projeto com dependência do sistema.

## Dependências do sistema

Dependências são necessárias para as features correspondentes, não necessariamente para carregar todas as partes da shell.

### Base e sessão

| Dependência | Usada por | Estado |
| --- | --- | --- |
| Quickshell com módulos QML usados: Hyprland, Wayland, Networking, Bluetooth, PipeWire, MPRIS e UPower | Shell inteira | Build precisa incluir módulos importados. |
| Hyprland e `hyprctl` | Workspaces, monitores, IPC e Wallhaven | Necessários nesta configuração. |
| D-Bus de sessão | Notificações, tray e integrações | Necessário. |
| JetBrainsMono Nerd Font e Material Symbols Rounded | Texto e ícones | Necessárias para a aparência e ligaduras esperadas. |
| Aplicativos com arquivos `.desktop` | Launcher | Cada aplicativo precisa de entrada para aparecer corretamente. |

### Serviços e ferramentas

| Dependência | Usada por | Estado |
| --- | --- | --- |
| NetworkManager ativo | Wi-Fi via Quickshell Networking | Necessário para Wi-Fi. |
| BlueZ (`bluetoothd`) e `bluetoothctl` | Estado, descoberta e operações pela API nativa; `bluetoothctl` só como agente de pareamento (PIN/confirmação) | Necessários para Bluetooth. |
| PipeWire e gerenciador de sessão (normalmente WirePlumber) | Controles de áudio e indicadores de captura | Necessários para áudio/microfone. |
| Player MPRIS compatível | Módulo Media | Opcional. |
| UPower e `upower` | Bateria e propriedades | Necessários para bateria; métricas variam por hardware. |
| `busctl` | Saúde/ciclos no Battery Menu | Necessário para consultas extras. |
| `power-profiles-daemon` | Perfis de energia | Necessário; `services/PowerProfiles.qml` usa a API nativa `Quickshell.Services.UPower` (o `powerprofilesctl` não é mais chamado). O estado fica `balanced` por instantes até o D-Bus responder. |
| `brightnessctl` | Alterar brilho | Necessário em hardware compatível; conferir permissões. |
| `curl` | Busca/download Wallhaven | Necessário para Wallhaven. |
| `nmcli` (NetworkManager) | DNS por rede no menu de Wi-Fi (`scripts/dns.sh`) | Necessário só para a seção de DNS; vem com o NetworkManager. |
| `grim` e ImageMagick (`magick`) | Screenshot e recorte em pixels | Necessários para o seletor integrado. |
| `wl-clipboard` (`wl-copy`) | Copiar screenshot | Necessário para enviar captura à área de transferência. |
| `libnotify` (`notify-send`) | Confirmação após screenshot/teste de notificações | Opcional para screenshot; útil para validação. |
| `swww` ou `awww` | Aplicar wallpapers | Um deles e seu daemon de sessão são necessários. |
| Matugen | Geração de paleta | Necessário para atualizar cores pelo wallpaper. |
| `kde-material-you-colors` e wrapper Matugen correspondente | Sincronização de cores KDE/Qt | Dependência opcional do ambiente integrado; `scripts/apply_colors.sh` verifica wrapper. |
| `kitty`, hooks GTK, `pywalfox`, `spotifast`, Neovim | Pós-hooks do `scripts/apply_colors.sh` | Opcionais; script tenta executar apenas quando disponíveis. Mako não é mais usado (hook removido). |
| `hyprlock` | Bloqueio de sessão | Necessário para Lock. |
| `hyprshutdown` | Wlogout e comandos de sessão | Necessário para o fluxo Wlogout atual. |
| `systemctl`, `shutdown`, `reboot` | Ações de energia | Necessários para as ações correspondentes; ambiente atual usa systemd. |
| `find`, `mkdir`, `ln`, `sh`, `bash`, `awk`, `cat`, `which`, `grep`, `cp`, `pkill` | Scripts e helpers | Ferramentas padrão esperadas no ambiente. |
| `wl-paste` e Python 3 | Captura do clipboard | Necessários para `services/ClipboardHistory.qml` e `scripts/clipboard-capture.py`; não requer `cliphist`. |

### Checklist de instalação nova

1. Instalar Quickshell com os módulos usados e iniciar D-Bus/Hyprland corretamente.
2. Instalar/iniciar NetworkManager, BlueZ, PipeWire + gerenciador de sessão e UPower conforme as features desejadas.
3. Instalar JetBrainsMono Nerd Font e Material Symbols Rounded.
4. Escolher `swww` ou `awww`, iniciar daemon e instalar Matugen.
5. Instalar dependências opcionais de integração de cores (wrapper KDE/Qt, Kitty, hooks GTK) somente se desejadas.
6. Instalar opcionais de hardware/sessão usados: `brightnessctl`, `power-profiles-daemon`, `hyprlock`, `hyprshutdown`.
7. Garantir que só um servidor de notificações esteja ativo; atualmente é Quickshell. Mako pode ser usado para teste apenas se o servidor da shell estiver desligado.
8. Manter um manifesto de instalação por distribuição separando obrigatório, opcional e planejado.

## Histórico de validação e cuidados

- Em 2026-10-24, começou a configuração persistente em `settings.json`, na raiz do shell. O arquivo é criado com defaults se ausente e contém `bar.showFocusedApp` e `bar.showDate`; alterações externas são observadas. O botão de ação duplicado em Wallpaper/Wallhaven foi extraído para `widgets/ActionButton.qml`.
- Em 2026-10-24, o ArchMenu ganhou uma aba Configurações com switches para `bar.showFocusedApp` e `bar.showDate`; os valores continuam sendo gravados automaticamente em `settings.json` pelo `Preferences.qml`.
- Em 2026-10-24, as configurações persistentes da barra foram ampliadas com `showTray`, `showDeviceIndicators`, `showSystemStatus` e `showMedia`. Todos usam `true` como padrão para manter a barra atual; a aba Configurações ganhou switches correspondentes.
- Em 2026-10-24, `launcher.prioritizeUsage` passou a controlar o desempate dos resultados do launcher por uso recente. O padrão `true` preserva o ranking atual; desativado, resultados de relevância igual seguem ordem alfabética.
- Em 2026-10-24, a pasta carregada com sucesso no seletor de wallpapers passou a ser persistida em `wallpaper.directory` e compartilhada com os downloads do Wallhaven; uma pasta inválida não substitui a última pasta válida.
- Em 2026-10-25, a duração padrão dos pop-ups passou a ser ajustável de 1 a 10 segundos em `notifications.defaultTimeoutSeconds`, com padrão de 3 segundos. O timeout positivo enviado pelo aplicativo continua valendo; `0` permanece sem expiração.
- Em 2026-10-25, o runtime local entregou timeouts positivos em milissegundos, apesar da documentação da propriedade indicar segundos. Multiplicar por 1000 fazia `notify-send -t 3000` durar 50 min; o timer agora usa o valor recebido diretamente. O teste confirmou o disparo em 3000 ms e os logs temporários foram removidos.
- Em 2026-10-25, tentei mudar o foco do overlay de `OnDemand` para `Exclusive` para liberar o mouse em jogos; o usuário confirmou que não resolveu. Essa tentativa foi substituída pelo fluxo `hyprshot --freeze` descrito abaixo.
- Em 2026-10-25, após o foco exclusivo não resolver, comparei com Hyprperk e end-4: ambos usam congelamento externo (`grimblast --freeze` ou `hyprshot --freeze`, com `hyprpicker`) antes do seletor. O Quickshell agora delega região/janela ao `hyprshot --freeze`; `hyprshot`, `hyprpicker` e `slurp` estão instalados.
- Em 2026-10-26, o usuário validou que o seletor `hyprshot --freeze` funciona corretamente em jogos fullscreen; removida a pendência de teste manual nesse cenário.
- Em 2026-10-26, a barra ganhou um botão permanente de microfone ao lado do volume para alternar o mute do dispositivo de entrada padrão. Os seletores de dispositivo do Mixer agora preferem o default ativo e usam o dispositivo preferido como fallback apenas quando o default não aparece na lista.
- Em 2026-10-26, o usuário confirmou que o botão de microfone e a seleção/fallback de dispositivos funcionam corretamente.
- Em 2026-10-24, grupos ocultos da barra passaram a reservar largura zero. As margens entre mídia/status agora acompanham a visibilidade, para recompor o espaço ao ocultar módulos nas configurações.
- Em 2026-10-24, o botão DND foi removido da aba Atalhos por duplicar o controle dos controles rápidos; `SUPER+N` e o indicador da barra permanecem.
- Em 2026-10-24, Avisos, Mixer, Bateria e Configurações passaram a compartilhar uma única área `StackLayout` no ArchMenu. Isso mantém a região superior independente do conteúdo ativo da aba e evita que páginas inativas participem da geometria.
- Em 2026-10-24, o perfil de energia podia ficar no default `balanced` quando a aba Bateria consultava antes de terminar a detecção do `powerprofilesctl`. O serviço agora busca o perfil assim que confirma o executável e só aceita valores conhecidos; `powerprofilesctl get` retornou `performance` nesta sessão.
- Em 2026-10-24, a largura do ArchMenu passou a respeitar a área disponível do monitor; abaixo de 360 px, a navegação usa ícones com tooltips em vez de rótulos, e os nomes dos cartões de Wi-Fi/Bluetooth podem ser reduzidos e truncados sem invadir os controles.
- Em 2026-10-24, telas abaixo de 800 px de altura usam cartões de conectividade, microfone e mídia mais baixos, com capa e espaçamento reduzidos. A área central do ArchMenu permanece rolável acima do calendário compacto.
- Em 2026-10-24, BatteryDetails passa a usar uma coluna para as métricas em painéis abaixo de 340 px e recolhe os rótulos dos perfis de energia para ícones com tooltip; isso preserva leitura e área de toque em largura curta.
- Em 2026-10-24, foi criado `modules/PopupGeometry.js` para limitar larguras/alturas ao monitor; Calendário, Mídia, Uso do Sistema, ArchMenu e notificações passam a receber a tela de origem explicitamente. Uso do Sistema e pilhas de notificações ganham rolagem vertical em telas baixas, e cartões de launcher, clipboard, cheatsheet e seletores evitam dimensões negativas em janelas pequenas.
- Em 2026-10-24, os botões locais de fechar do ArchMenu/menu de áudio e os controles de energia/expansão de Wi-Fi e Bluetooth no ArchMenu passaram a usar `widgets/IconButton.qml`, reduzindo duplicação de estilo e mantendo rótulos acessíveis e ações existentes.
- Em 2026-10-24, a prévia de janela passou do título do aplicativo para cada número de workspace: após 450 ms de hover, mostra ao vivo a janela representativa daquele workspace e descarrega o componente ao sair do número. O stream existe apenas enquanto a prévia está carregada; workspaces vazios não capturam. O recurso depende de `hyprland-toplevel-export-v1`.
- Em 2026-10-24, os controles repetidos foram consolidados: botões de ícone usam `widgets/IconButton.qml`, ações de texto usam `widgets/LabelButton.qml`, campos de busca/entrada usam `widgets/ThemedTextField.qml`, sliders de áudio usam `widgets/ThemedSlider.qml` e as barras de rolagem passaram a usar `widgets/ThemeScrollBar.qml`. Ações compostas e controles com layout próprio (como cabeçalhos de grupos) continuam locais.
- Em 2026-10-24, os overlays Launcher, Clipboard, Wallpaper e Wallhaven passaram a manter o `PanelWindow` e o `LazyLoader` ativos durante a animação de saída. `widgets/PopupLoadState.qml` segura o carregamento por 440 ms, cobrindo os 400 ms das transições de opacidade/escala e uma pequena margem; foco e interação são desativados assim que o fechamento começa. O `qs` recarregou com `Configuration Loaded`.
- Em 2026-10-24, a inicialização do Quickshell detectou e corrigiu dois erros da revisão responsiva: faltava importar `QtQuick.Controls` para o `ScrollView` do Uso do Sistema, e faltava fechar o bloco externo em `NotificationPopups.qml`. Depois disso, a configuração carregou e o ArchMenu abriu sem erros QML.
- Em 2026-10-24, o botão de detalhes do Bluetooth agora fecha a lista mesmo quando o adaptador está desligado; abrir/fechar os detalhes deixou de depender do estado de energia do adaptador.

- Em 2026-10-16, o mixer por aplicativo foi alinhado ao modelo do end-4: nós PipeWire são expostos pelo serviço de áudio em listas `list<var>`, o `Repeater` usa `ScriptModel` e mute/volume passam por funções com checagem do nó. `wpctl status` confirmou duas streams de saída ativas do Firefox; a interação visual e os ajustes ainda precisam de validação manual.
- Em 2026-10-16, ao revisar o seletor de screenshots, o log mostrou que o campo `client.monitor` é numérico; comparar com o nome da saída deixava a seleção de janelas vazia. O filtro agora usa `monitor.id`. O `Image` do fundo também passou a receber o caminho só após a captura temporária terminar, evitando tentativa de leitura antes do arquivo existir. `grim` foi validado com a saída `DP-1` em 1920×1080, e o cancelamento remove o arquivo temporário. A cópia final de uma janela/região ainda requer validação manual.
- Em 2026-10-16, a lista Bluetooth passou a reagrupar após atualizar conexões e ordenar conectados/pareados/disponíveis. A descoberta começa ao expandir os detalhes e termina ao recolher ou fechar o painel; removido um refresh de dispositivos desnecessário ao parar a busca.
- Em 2026-10-16, consulta ao BlueZ confirmou `hci0` com `Soft blocked: yes`, `Hard blocked: no` e estado `off-blocked`. O botão agora tenta retirar o bloqueio leve usando `rfkill`; se a política do sistema negar a ação, o controle pode continuar bloqueado.
- Em 2026-10-07, o Quickshell assumiu `org.freedesktop.Notifications`; `notify-send` retornou sucesso e o usuário confirmou o pop-up. A linha de inicialização do Mako foi comentada no autostart.
- Para notificações sem timeout definido (`-1`), o tempo padrão é configurável entre 1 e 10 s, com 3 s por padrão. Valores positivos recebidos são respeitados em milissegundos; `0` mantém o aviso até fechamento manual. Até 5 pop-ups aparecem simultaneamente. Não Perturbe suprime pop-ups, mantendo notificações no centro. Imagens aparecem no pop-up, sem retenção no histórico. Ações são suportadas enquanto a notificação permanece ativa; resposta inline não é anunciada como suportada.
- O X do pop-up arquiva como lida no centro; X dentro do centro remove do histórico. Histórico de notificações limitado a 50 entradas e mantido em memória.
- Não iniciar Mako junto com o servidor do Quickshell, pois ambos disputam `org.freedesktop.Notifications`. Para rollback, desligar o servidor da shell antes de reativar Mako.
- Referências históricas da API: [NotificationServer](https://quickshell.org/docs/v0.3.1/types/Quickshell.Services.Notifications/NotificationServer/) e [Notification](https://quickshell.org/docs/v0.3.1/types/Quickshell.Services.Notifications/Notification/).

## Apêndice: documentos de origem consolidados

As três seções abaixo preservam os documentos anteriores para não perder decisões, auditorias, estimativas e detalhes. Elas são registros históricos: quando divergirem do **Estado atual** ou das correções acima, prevalecem as seções atuais deste diário.



# Origem: FEATURES.md (snapshot anterior)

# Ideias de recursos para o Quickshell

Este documento registra funcionalidades planejadas e o estado das que já tiveram uma primeira versão implementada. Ao planejar cada uma, priorizar carregamento sob demanda e evitar serviços ou consultas em segundo plano sem necessidade.

## Sugestões

1. **Painel de áudio** — primeira versão implementada
   - Ajustar a saída padrão, silenciar o microfone e indicar aplicativos conectados à captura.
   - Abrir o `pavucontrol` para seleção de dispositivos e ajustes avançados.
   - Monitorar conexões de captura do PipeWire por eventos, sem polling.

2. **Central de atalhos configuráveis**
   - Reunir ações como bloquear a tela, alternar Não Perturbe e abrir ferramentas do sistema.
   - Oferecer botões no shell e atalhos de teclado configuráveis.

3. **Painel unificado de controles e notificações** — primeira versão implementada
   - Reunir controles rápidos de Wi-Fi, Bluetooth e Não Perturbe, sliders de brilho e volume, mídia ativa e notificações num painel vertical.
   - Manter os detalhes de redes e dispositivos Bluetooth recolhidos até serem abertos; o perfil de energia continua no menu da bateria.
   - Mostrar o tempo ligado no cabeçalho e abrir o wlogout por um único botão de energia.
   - O painel é carregado sob demanda e o conteúdo rola em telas menores.

4. **Indicadores de microfone e câmera** — primeira versão implementada
   - Mostrar na barra quando um aplicativo está capturando áudio ou usando uma câmera pelo PipeWire, identificando os aplicativos conectados.
   - O ícone do microfone permite silenciar/reativar a captura com clique ou teclado; o estado e os aplicativos também aparecem no menu de áudio.
   - A câmera tem indicador e tooltip com os aplicativos em uso. A detecção acompanha conexões ativas do PipeWire, sem polling.
   - Limitação da primeira versão: acessos diretos a dispositivos V4L2 que não passem pelo PipeWire podem não aparecer. Não há controle genérico de mute da câmera implementado.

5. **Busca ampliada no launcher**
   - Integrar busca de arquivos, ações e comandos ao launcher atual.
   - Manter a interface sob demanda e avaliar dependências e custo de indexação antes de escolher a estratégia de busca.

6. **Resumo de bateria e energia na barra**
   - Exibir previsões e informações de saúde usando os dados já disponíveis no menu da bateria.
   - Evitar consultas adicionais contínuas.

7. **Perfis de contexto**
   - Agrupar configurações como Não Perturbe, perfil de energia e wallpaper em uma ação.
   - Começar com alternância manual; automações podem ser consideradas depois.

8. **Histórico da área de transferência** — primeira versão implementada
   - Pesquisar e reutilizar itens recentes pelo menu do QuickShell.
   - O histórico existe apenas na sessão, guarda texto com limites de quantidade e tamanho e pode ser limpo manualmente.
   - Ainda não há detecção de senhas; evitar copiar conteúdo sensível ou limpar o histórico após usá-lo.

## Ordem inicial sugerida

O histórico da área de transferência, o painel de áudio, a primeira versão dos indicadores de microfone e câmera e a primeira versão do **painel unificado de controles e notificações** estão implementados. Os próximos focos são a **central de atalhos** e a **busca ampliada do launcher**, mantendo interfaces sob demanda e evitando consultas contínuas em segundo plano.


# Origem: VISUAL_REFINEMENT_PLAN.md (snapshot anterior)

# Plano de refinamento visual

Objetivo: aproximar a consistência e a hierarquia do end-4 sem abandonar o Material 3 dinâmico do Matugen nem a identidade atual do shell.

## Base implementada

- Adicionada uma escala semântica compartilhada em `Theme.qml` para superfícies, bordas, espaçamento, raios e estados interativos.
- Adicionada uma escala compartilhada de movimento inspirada no end-4, com curvas Bézier expressivas e tempos distintos para efeitos, deslocamento, entrada, saída e redimensionamento.
- Criados componentes compartilhados de cartão, botão de ícone e aba segmentada; aplicados ao painel, calendário, histórico e abas do mixer.
- A lista de notificações agora anima a expansão dos grupos e a entrada/remoção de grupos.
- O grupo direito da barra ganha fundo colorido e transição ao passar o mouse, ao receber foco do teclado ou enquanto o painel correspondente estiver aberto.
- O calendário continua numa região ancorada no rodapé do painel; seu recolhimento afeta sua própria área, enquanto a lista ocupa a área rolável disponível.
- Em telas estreitas o painel limita sua largura ao espaço disponível; o estado recolhido/expandido do calendário é compartilhado entre aberturas durante a sessão.

## Refinamentos concluídos

- O painel mantém controles principais e conteúdo numa área rolável, enquanto calendário fica ancorado no rodapé.
- As listas expandidas de Wi-Fi e Bluetooth têm altura limitada de acordo com a tela, rolagem própria e barra de rolagem discreta.
- Ao navegar com Tab, o item focado nas listas é trazido à vista tanto na lista interna quanto no painel.
- As linhas de rede e dispositivos expõem nome e estado ao leitor de tela; ações principais e de remoção podem ser acionadas pelo teclado.
- As barras de rolagem do painel e do histórico usam a mesma aparência temática.
- Estados de foco usam cores semânticas de primeiro plano e destaque; o grupo da barra mantém fundo colorido no hover/foco, sem borda luminosa.
- O calendário reduz espaçamentos em telas baixas e mantém seu estado aberto/recolhido entre aberturas do painel.
- Workspaces, calendário, histórico de notificações, sliders do OSD, botões de ícone, abas e grupos da barra usam transições alinhadas à escala de movimento compartilhada.
- Menus de áudio, bateria, controles/notificações, mídia, calendário e uso do sistema entram com deslocamento curto e curva de desaceleração expressiva.

## Verificação visual pendente

- Conferir contraste em diferentes paletas Matugen e recorte/rolagem em resoluções baixas e em mais de um monitor.
- A recarga automática do Quickshell foi observada, mas a verificação manual em telas e monitores distintos depende de abrir o painel nessas condições.

## Diretrizes

- Usar cores de superfície do Material 3 em vez de construir todos os níveis com transparências sobre o texto.
- Reservar a cor de destaque para seleção, foco e ações primárias.
- Manter animações curtas e funcionais; não animar valores que causem reposicionamento inesperado de controles.
- Manter menus sob demanda e não adicionar polling visual em segundo plano.


# Origem: system_plan.md (snapshot anterior)

# Plano geral do Quickshell

Documento central para o roadmap, notificações, auditoria técnica/visual e dependências desta configuração. Atualizado em **2026-10-07**. A meta é fazer do Quickshell o centro de interação e controle do desktop, mantendo Hyprland e os serviços especializados como backends.

## Visão e limites

Quickshell deve concentrar a interface diária: barra, menus, launcher, notificações, seletores e controles rápidos. Não precisa substituir o compositor, os serviços de rede/áudio/energia, nem aplicativos especializados.

- Hyprland continua responsável pela sessão, janelas, workspaces e regras do compositor.
- NetworkManager, BlueZ, PipeWire, UPower e serviços equivalentes continuam realizando o trabalho de sistema.
- Manter `hyprlock` para bloquear a sessão até que uma solução própria tenha autenticação e comportamento de segurança comprovados.
- Abrir um gerenciador de arquivos instalado em vez de criar um dentro da shell.
- Recursos opcionais devem falhar com estado/mensagem claros se suas dependências não estiverem instaladas.

## O que já existe

- Barra, workspaces, bandeja, relógio, mídia e indicadores de sistema.
- Application Launcher com busca e histórico de uso.
- Seletor de wallpapers local e Wallhaven, aplicação via `swww`/`awww` e geração de paleta com Matugen.
- Controles de volume, brilho, bateria e perfis de energia.
- Arch Menu com controles de Wi-Fi e Bluetooth e ações de sessão.
- Popups de notificação, Notification Center, indicador na barra e IPC.
- Wlogout e comandos IPC para abrir recursos da shell.
- Seletor de screenshot integrado via `hyprshot --freeze`, com seleção de região/janela, gravação em Screenshots e cópia para o clipboard.

## Roadmap

### Prioridade 1 — concluir a validação das notificações

O serviço, os popups, o centro, o indicador e o IPC já estão implementados. Em 2026-10-07, o Quickshell assumiu `org.freedesktop.Notifications`; `notify-send` retornou sucesso e o usuário confirmou que viu o popup. A linha de inicialização do Mako está comentada no autostart.

Estado e comportamento atuais:

- Histórico limitado a 50 entradas e mantido em memória, sem gravar o texto das mensagens em disco.
- X do popup arquiva a notificação como lida no centro; X dentro do centro remove o item do histórico.
- Duração padrão ajustável entre 1 e 10 s para notificações sem timeout definido (`-1`); valores positivos informados pelo aplicativo são respeitados em milissegundos e zero mantém a notificação até ela ser fechada.
- Até cinco popups aparecem ao mesmo tempo.
- Ações do aplicativo são suportadas enquanto a notificação permanece ativa. Resposta inline não é anunciada como suportada.
- Imagens aparecem nos popups e não ficam retidas no histórico.
- Não Perturbe suprime popups, mas preserva as notificações no centro.
- IPC: `shell toggleNotificationCenter`.

Validação manual que ainda vale fazer: imagens, botões de ação, urgências, timeouts solicitados pelos aplicativos, Não Perturbe, arquivar/remover, limpeza do histórico, reload e uso em múltiplos monitores. Não iniciar Mako junto com o servidor do Quickshell, pois ambos disputam o nome D-Bus. Rollback: desativar o servidor de notificações do Quickshell antes de reativar Mako.

Referências da API: [NotificationServer](https://quickshell.org/docs/v0.3.1/types/Quickshell.Services.Notifications/NotificationServer/) e [Notification](https://quickshell.org/docs/v0.3.1/types/Quickshell.Services.Notifications/Notification/).

### Prioridade 2 — evoluir o Arch Menu

- Seleção de dispositivos de saída/entrada, volume de saída e mute do microfone já estão implementados no Mixer; o usuário confirmou o botão da barra e o fallback dos dispositivos. Falta validar visual e funcionalmente os controles por aplicativo.
- Adicionar configurações avançadas da conexão: DNS personalizado para IPv4 e IPv6, com opção de voltar ao DNS automático fornecido pela rede. Considerar também exibir o método/endereço atual e validar os valores antes de aplicar.
- Revisar navegação por teclado, estados indisponíveis, erros e layouts em telas menores.
- Dividir `modules/ArchMenu.qml` em UI/serviços de Wi-Fi, Bluetooth e ações de sessão, preservando o comportamento em cada etapa.
- O menu usa as APIs Networking/Bluetooth do Quickshell para estado e descoberta; operações Bluetooth também chamam `bluetoothctl`. NetworkManager e BlueZ permanecem como serviços.
- Para edição dos perfis DNS do NetworkManager, avaliar `nmcli` ou uma API equivalente. O código atual não depende de `nmcli`; se escolhido, ele será uma dependência nova para esta função.
- Depois da separação, prototipar APIs nativas para reduzir parsing/polling somente se a cobertura funcional permanecer equivalente.

### Prioridade 3 — clipboard no launcher

Adicionar busca e reuso do histórico usando `cliphist` e `wl-clipboard` como ferramentas externas. Antes de implementar, definir retenção e tratamento de conteúdo sensível. O launcher será a interface, sem criar um daemon de clipboard próprio.

### Prioridade 4 — configurações da shell

Criar uma tela para opções atualmente fixas/distribuídas: duração de notificações, preferências do launcher, diretório de wallpapers, comportamento da barra e atalhos. Persistir preferências em formato simples e fornecer defaults seguros para instalação nova.

### Prioridade 5 — gravação de tela

A captura de tela por região e por janela já funciona via `hyprshot --freeze`, incluindo em jogos fullscreen. A gravação de vídeo continua planejada; escolher ferramenta e formatos antes de fechar dependências.

## Auditoria técnica e visual

Leitura estática de `Theme.qml`, `Colors.qml`, `shell.qml`, módulos e widgets em **2026-10-06**, considerando Quickshell 0.3.1. Não foram feitas medições de CPU/RAM nem validação completa de runtime. Os ganhos citados são estimativas, não medições.

### Ações de manutenção que valem considerar

1. **Validar resoluções e múltiplos monitores.** A barra posiciona grupos esquerdo, central e direito de forma independente; mídia pode ocupar até 350 px. Há risco de colisões em telas estreitas ou bandejas grandes, mas a leitura estática não confirma colisão em resolução específica. Alguns popups têm tamanho fixo e abrem abaixo da barra; Arch Menu tem lista Wi-Fi limitada/rolável, mas a lista Bluetooth e o painel total podem precisar de limites. Validar na tela menor e só então compactar, limitar altura/rolagem ou reposicionar para cima.
2. **Reduzir polling do brilho.** `services/Brightness.qml` consulta sysfs por processo a cada 200 ms. Considerar 500 ms–1 s e conferir a resposta às teclas Fn; benefício esperado é modesto, com possível pequeno atraso visual.
3. **Separar `ArchMenu.qml`.** Concluído em 2026-11-06 (UI em `modules/archmenu/`, Bluetooth e Wi-Fi em `services/`). Pendente apenas a validação manual das interações (expandir/escanear/conectar/esquecer dispositivos, senha de Wi-Fi).
4. **Revisar idioma.** Concluído em 2026-11-06: toda a UI está em inglês. Localização configurável só se houver intenção de suportar idiomas diferentes.
5. **Documentar famílias de ícones.** A configuração usa JetBrainsMono Nerd Font e Material Symbols Rounded. Ambas são dependências visuais atuais; centralizar tamanhos recorrentes no tema e declarar `font.family` onde hoje depende da fonte padrão.
6. **Centralizar tokens visuais recorrentes.** Raios, bordas, scrim e fundos de legenda aparecem como literais em launcher, seletores, Arch Menu e popups. Adicionar tokens semânticos para superfícies/campos quando esses arquivos forem editados; não transformar todo espaçamento isolado em token.
7. **Rever carregamento de cores do Wlogout.** Resolvido em 2026-11-06: o modo standalone foi removido e o componente usa apenas `Theme.qml`.
8. **Avaliar cache do Wallhaven apenas se necessário.** O cache de JSON dura enquanto o seletor está aberto e é limpo ao fechar ou iniciar outra busca. Limitar páginas próximas só se sessões longas mostrarem consumo relevante.

### Melhorias de baixo impacto ou adiáveis

- Extrair layout comum entre `VolumeOSD.qml` e `BrightnessOSD.qml` se esses widgets receberem mudanças visuais; os gatilhos continuam separados e o ganho é de manutenção, não de desempenho.
- `PowerProfiles.qml` foi migrado em 2026-11-06 para `UPower.PowerProfiles` (nativo, sem polling nem `which`/`powerprofilesctl`). O `SystemStats` só amostra enquanto o indicador de CPU/memória está visível ou o popup de detalhes está aberto.
- Não há evidência para reescrever o launcher em C++: o catálogo observado tinha cerca de 92 `.desktop`, a busca opera numa lista limitada e a exibição usa `ListView`.
- Não há evidência de pressão de RAM pelo histórico do launcher, que guarda contagem e último uso por app.
- Evitar agrupar comandos de rede num processo só; isso aumenta acoplamento do parsing.
- Não centralizar ações de sessão até definir uma semântica comum entre Arch Menu e Battery Menu.
- Unificar OSDs não é uma otimização de performance.

### Observações de consistência já resolvidas ou sem ação necessária

- Regras de ícone/estado de bateria estão em `services/BatteryRules.js`.
- Cor de destaque do relógio é centralizada em `accentColor`.
- `modules/ModuleGroup.qml` fornece a moldura compartilhada da barra.
- Os popups relevantes recebem provedores de posição.
- Métricas de CPU/memória leem `/proc/stat` e `/proc/meminfo` a cada cinco segundos; não há indicação de que isso deva ser priorizado.
- Launcher, seletor local e Wallhaven compartilham tema, mas têm dimensões diferentes de acordo com o conteúdo. O Wlogout também tem composição própria intencional.
- Wallhaven usa `hyprctl -j monitors` para filtrar por resolução, mas baixa o arquivo original da API; não redimensiona localmente.

## Dependências

Inventário baseado nos comandos/imports atuais. “Obrigatória” significa necessária para a feature correspondente, não necessariamente para carregar todas as partes da shell. Serviços e pacotes variam por distribuição.

### Base e sessão

| Dependência | Usada por | Estado |
| --- | --- | --- |
| Quickshell 0.3.1 com módulos QML usados: Hyprland, Wayland, Networking, Bluetooth, PipeWire, MPRIS e UPower | Shell inteira | Obrigatória; build sem algum módulo importado pode falhar ao carregar. |
| Hyprland e `hyprctl` | Workspaces, monitores, IPC e Wallhaven | Obrigatórios nesta configuração. |
| D-Bus de sessão | Notificações, tray e integrações | Obrigatório. |
| JetBrainsMono Nerd Font e Material Symbols Rounded | Texto/ícones | Necessárias para aparência e ligaduras esperadas. |
| Aplicativos com arquivos `.desktop` | Launcher | Cada aplicativo precisa de uma entrada para aparecer corretamente. |

### Serviços e ferramentas

| Dependência | Usada por | Estado |
| --- | --- | --- |
| NetworkManager ativo | Wi-Fi no Arch Menu via Quickshell Networking | Necessário para Wi-Fi. |
| BlueZ (`bluetoothd`) e `bluetoothctl` | Estado, descoberta, pareamento e operações Bluetooth | Necessários para Bluetooth. |
| PipeWire e gerenciador de sessão (normalmente WirePlumber) | Controles de áudio | Necessários para áudio. |
| Player MPRIS compatível | Módulo Media | Opcional; necessário para controles de mídia úteis. |
| UPower e `upower` | Bateria e consulta de propriedades | Necessários para bateria; algumas métricas dependem do hardware. |
| `busctl` | Saúde/ciclos no Battery Menu | Necessário para essas consultas extras. |
| `power-profiles-daemon` | Perfis de energia | Necessário; acessado pela API nativa do Quickshell (sem `powerprofilesctl`). |
| `brightnessctl` | Alterar brilho | Necessário em hardware com backlight compatível; conferir permissões. |
| `curl` | Busca/download Wallhaven | Necessário para Wallhaven. |
| `hyprshot`, `hyprpicker` e `slurp` | Captura congelada e seleção de região/janela | Necessários para o seletor atual; `hyprpicker` congela a saída quando `hyprshot --freeze` é usado. |
| `grim` | Captura de imagem usada por `hyprshot` | Dependência do hyprshot. |
| `wl-clipboard` (`wl-copy`) | Copiar screenshot | Obrigatório para enviar a captura à área de transferência. |
| `libnotify` (`notify-send`) | Confirmação após screenshot | Opcional; a captura e cópia continuam funcionando sem ele. |
| `swww` ou `awww` | Aplicar wallpapers | Um deles é necessário e seu daemon deve iniciar na sessão. O código tenta `swww` e depois `awww`. |
| Matugen e `scripts/apply_colors.sh` | Atualização de paleta após wallpaper | Necessários para o fluxo atual. O script fica dentro do projeto e concentra todos os hooks. |
| `hyprlock` | Bloqueio de sessão | Necessário para Lock. |
| `hyprshutdown` | Wlogout e comandos de sessão | Necessário para fluxo Wlogout atual. |
| `systemctl`, `shutdown`, `reboot` | Energia e sessão | Necessários para as ações correspondentes; ambiente atual usa systemd. |
| `find`, `mkdir`, `ln`, `sh`, `bash`, `awk`, `cat`, `which` | Wallpapers, queries e helpers | Ferramentas padrão esperadas no ambiente Arch/base. |
| Mako ou outro daemon de notificação | Nenhum no modo atual | Não iniciar junto com o Quickshell; disputa `org.freedesktop.Notifications`. `notify-send` é útil para validação, não requisito de runtime. |

### Dependências planejadas

| Implementação | Dependências candidatas | Observações |
| --- | --- | --- |
| Clipboard no launcher | `cliphist`, `wl-clipboard` | Definir política de retenção e conteúdo sensível. |
| Configurações DNS IPv4/IPv6 no Arch Menu | NetworkManager; possivelmente `nmcli` | Planejada. Permitir DNS manual e retorno ao modo automático sem quebrar perfis já existentes. |
| Gravação de tela | A escolher | Selecionar ferramenta e formatos antes de adicionar à instalação. |

## Checklist para instalação nova

1. Instalar uma build do Quickshell que inclua os módulos listados e iniciar a sessão D-Bus/Hyprland corretamente.
2. Instalar/iniciar NetworkManager, BlueZ, PipeWire + gerenciador de sessão e UPower conforme as features desejadas.
3. Instalar fontes JetBrainsMono Nerd Font, IosevkaTerm Nerd Font, Departure Mono e Material Symbols Rounded. Fonte instalada com a sessão aberta só aparece após **reiniciar o processo** do Quickshell (o hot reload mantém o banco de fontes do Qt; texto cai em Noto Sans sem aviso).
4. Escolher `swww` ou `awww`, iniciar seu daemon e instalar Matugen.
5. O `scripts/apply_colors.sh` já faz parte do projeto; confirmar apenas que o Matugen está instalado e que o `config.toml` tem os templates (sem `post_hook`).
6. Instalar os opcionais de hardware/sessão que serão usados: `brightnessctl`, `power-profiles-daemon`, `hyprlock`, `hyprshutdown`.
7. Garantir que só um daemon de notificações esteja ativo.
8. Criar um manifesto específico do Arch separando obrigatório, opcional e planejado. Este documento é inventário, não instalador.

## Ordem de execução consolidada

1. Validar fluxos pendentes de notificações e instalação/daemon.
2. Conferir layouts na menor resolução e uniformizar textos/fontes conforme necessário.
3. Polir o Arch Menu, adicionar controles de áudio e extrair componentes gradualmente.
4. Reduzir polling do brilho e observar responsividade.
5. Integrar clipboard ao launcher.
6. Criar configurações persistentes da shell.
7. Avaliar captura/gravação, API nativa para Wi-Fi/Bluetooth e demais refatorações quando houver benefício observado.
