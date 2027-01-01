# Atualizações

## V88_TESTE — 2027-01-01

- Mantém a UI Winds atual e calcula a altura dos cards pelas linhas reais. Padroniza margem/gap e agrupa títulos com seus campos, com mais espaço em sliders/toggles no mobile.
- Substitui o retângulo do menu mobile por um símbolo geométrico branco, com face40px/alvo48px, gesto de um dedo, cancelamento seguro e posição salva pelo mesmo arquivo.
- Adiciona busca por nome nos seletores e pools de bolas, camisas e PlayerCards. Mantém IDs, callbacks e seleções fora do filtro; permite digitar a busca sem perder o foco.
- Cacheia nomes dos metadados durante a leitura já existente e mantém a busca do Score Effect ao vivo. Nenhuma consulta ao servidor por tecla.
- Preserva a biblioteca visual nativa e os algoritmos daV87. Verificação com fixtures locais; sem execução real no Roblox/executor.


## V87_TESTE — 2027-01-01

- Centraliza a hitbox na PrimaryPart nativa e recupera o acompanhamento quando o centro é substituído, desaparece ou aparece depois do modelo. Partes decorativas que caem deixam de ser usadas como referência.
- Unifica a propriedade do helper com Silent Spike, preservando tamanho/cor atuais ao encerrar um uso temporário e restaurando helpers externos adotados.
- Adiciona Akari Dash Aim: ajusta somente a direção do contexto de cada dash nativo. O botão flutuante AIM ON/OFF apenas alterna a assistência; o botão do jogo continua responsável por executar/carregar a habilidade.
- Botão compacto com área de toque maior, arrasto com um dedo, estado visível, limites de tela e cancelamento sem acionamento. Nenhum input de gameplay é gerado pelo botão.
- Mantém o dash customizado anterior como Legacy, com os mesmos IDs/bind, e impede os dois modos ao mesmo tempo.
- Verificações locais públicas e execução privada de cinco módulos originais com engine/executor simulados. Não houve execução real em Roblox/executor; não há taxa de acerto garantida.


## V86_TESTE — 2026-12-31

- Substitui a pose artificial do Sharp pela entrada nativa de movimento de PlayerModule, equivalente a WASD/analógico. O próprio jogo produz pose, tilt e replicação.
- Mantém a câmera livre com direção contínua. A entrada já aplicada é mantida durante o golpe; ativar no meio de uma cortada não injeta um tilt novo.
- O pacote de ataque conserva o TiltDirection nativo; a assistência avalia esse vetor fixo e corrige somente a mira quando há uma solução.
- Restaura entrada manual/dono original no desligamento; suspende em foco/texto/solo/outras ações/controle aéreo e não gera eventos artificiais de teclado.
- Verificação:163arquivos compilados,48checks do loader,14.483checks públicos e720comparações privadas com corpo original de tilt. Engine/rede/renderer são simulados; não houve Roblox/executor real.


## V85_TESTE — 2026-12-31

- Corrige a referência de tilt/contato do Sharp: as características medidas são relativas ao corpo, mesmo quando a direção da cortada é redirecionada pela câmera.
- A escolha de tilt e partial passa a prever o próprio componente frente/trás nativo do vetor que será enviado e mostrado pela pose. A pose, a câmera e as demais opções mantêm seus mecanismos.
- Regressão nova reproduz a inconsistência na V84 e passa na V85, com projeção corporal independente, rotação de quadra, dois times/lados e envio nativo único.
- Verificação:162arquivos compilados,48checks do loader e14.171checks públicos. Os resultados de grade são sintéticos, não precisão em partida; não houve execução Roblox/executor.


## V84_TESTE — 2026-12-31

- Sharp Cut escolhe tilt A/D/S+A/S+D/neutro e partial em conjunto, inclusive a partir do neutro; contato e vetores previstos usam a referência da mira enviada.
- O boneco acompanha a pose planejada em Transform com restauração antes da animação; C0, input, câmera, raiz e colisão nativos não são alterados.
- Diagnóstico no início do card conserva a última tentativa. Seleção amarela é distinta de assistência aplicada verde; nenhuma cor garante o impacto.
- Minimum passa a mapear ao vivo a carga nativa para100% somente enquanto ela alcança o percentual; abaixo dele, retorna ao valor nativo sem latch ou realimentar a carga.
- Verificação:161arquivos compilados,48checks do loader,13.648checks públicos e100comparações privadas com o corpo original do Spring. Não houve execução em Roblox/executor.


## V83_TESTE — 2026-12-31 — Sharp Cut por câmera e TSH Barlock Minimum

- Sharp cut como nova opção do Auto Corner, com dois destinos entre rede e primeira linha, profundidade/margem ajustáveis e guias locais opcionais. Seleção por alinhamento real da câmera; bypass para olhar para trás, alvos ambíguos ou ângulo fora do cone.
- Partial contínuo limitado no pacote pós-contato, com o modelo empírico TSH. Sem girar câmera/boneco, escrever input/juntas/tilt nativo ou modificar a hitbox. Modelos inviáveis preservam o spike; Back corners e perfis antigos continuam disponíveis.
- Precedência idempotente do Sharp em relação a Redirect/Sanju, com falha protegida e um único RPC nativo. Validação de curva, carga, gravidade, potência e domínio do modelo. Status informa correção ou bypass.
- TSH Barlock Minimum separado: carregamento nativo até um percentual configurável (padrão 95%), depois completa para 100% até consumo. Saque/cooldown/respawn/troca/disable respeitados. Original e Legit preservados; modos exclusivos, com proteção contra callbacks de toggle já ultrapassados.
- Auto Receive Range V82 e demais módulos mantidos. UI de PC/mobile salva as novas opções. Dados brutos de places e corpos nativos usados em validação ficam fora do repositório. Sem playtest real ou taxa de acerto do Sharp medida.

## V82_TESTE — 2026-12-31 — range e antecipação configuráveis no Auto Receive

- Novo Receive trigger com Range como padrão e Hitbox como comparação da V81. Range abre por distância 3D/velocidade de aproximação, sem exigir previsão de interseção com a hitbox para iniciar a ação.
- Receive Range de 3–50 studs (padrão 20); Anticipation de 0–0,80 s em passos de 0,01 s (padrão 0,30 s). Ajustes em tempo real e persistência normal. Proximidade imediata de até 7 studs continua respeitando o raio; zero desliga apenas a previsão por tempo. Intervalo mínimo Range de 0,35 s.
- Ação nativa conserva validação real do contato, regras, payload e duração. Set mantém a força configurada e Bump usa a mínima; guardas de equipe/último toque, estado de jogo e cancelamento preservadas.
- Hitbox conserva Adaptive/Classic e previsão de giros; rótulos indicam o escopo dessas opções. Troca de gatilho cancela a ação pendente. Slider não interrompe a ação já aberta.
- Validação em validation/receive_range_v82.json; testes públicos antigos selecionam Hitbox explicitamente para conservar os cenários geométricos da V81. Testes novos cobrem o padrão Range, sliders, contato nativo e persistência PC/mobile. Sem playtest real.

## V81_TESTE — 2026-12-15 — limpeza dos arrastes da UI

- Corrige conexões de slider que continuavam ativas com menu fechado ou após uma nova interação sem release anterior. Arrastes são encerrados em ocultação, perda de foco, cancelamento, release, troca de aba e unload.
- Uma única interação por janela; toque acompanha o dedo original e não aceita interferência de outro dedo. O arraste do cabeçalho usa a mesma limpeza.
- Sliders evitam animação, callback e serialização de configuração para um valor igual ao anterior. Setters explícitos mantêm callbacks para restaurar configurações; cálculo do mouse usa a largura renderizada sob escala.
- Reprodução local: 100 movimentos ocultos passam de 100 animações/100 serializações na V80 para zero/zero. Os 144 novos checks incluem PC, Android, iOS, Windows com toque, botões de menu, foco e persistência. Pacote completo: 145 arquivos compilados, 48 checks do loader e 11.556 verificações funcionais passaram.
- Fontes de gameplay idênticas à V80. Identificação do relatório passa para V81; formatos de configuração e loader permanecem. Testes simulados, sem playtest Roblox; não comprovam a eliminação de toda travada relatada.

## V80_TESTE — 2026-12-13 — nomes e descoberta dos Score Effects

- Nomes oficiais DisplayName na seleção e no Random Effect Pool, em ordem alfabética; pesquisa também aceita IDs antigos. Callbacks, payloads e configurações conservam os IDs, inclusive com nomes iguais, vírgulas e renomeação posterior.
- Catálogo dedicado aos itens de tipo ScoreEffect; inclui Handler e acompanha o surgimento/remoção das definições. Requerimentos bem-sucedidos em cache, tentativas com espera progressiva para dependências incompletas, atualização manual e limpeza no unload.
- Preserva os dois impactos básicos; remove da seleção assets sem cadastro de item. Substituição no HitGround nativo permanece única, com restauração ao desligar.
- Suporte opcional a rótulos de dropdown restrito aos controles que o solicitam. Outros dropdowns mantêm seu caminho anterior. Base do loader normal V76; módulos de receive, shift, spins e corner não alterados.
- Testes locais e limites em validation/scoreeffect_v80.json; sem execução em servidor real.

## V76_TESTE — 2026-12-12 — Lucky Spins e proteção da parada, publicada no loader

- Publicada na main após autorização e confirmação de playtest do usuário. Bundle idêntico ao TXT da V76; nenhuma mudança funcional foi acrescentada na publicação. O endereço fixo do loader permanece igual.

- Auto Spin consulta somente LuckySpins e envia RF Roll com true. Não consome o saldo regular como alternativa. Falta de Lucky interrompe o ciclo.
- Iterações serializadas durante leitura, persistência, RPC e processamento; uma nova fase do Heartbeat não entra enquanto a anterior está resolvendo. Revalida geração/toggle e estilos imediatamente antes do pedido, após operações que podem ceder execução.
- Confere o ID FINAL da resposta com os alvos do pedido e atuais. Sequência precisa ser densa e conter IDs de texto válidos; resposta ambígua ou ID desconhecido para sem rollback. Aparições em posições intermediárias da animação não são tratadas como vitória.
- Vitória desativa a automação e o toggle antes de salvar o checkpoint. Limpa pendência, timeout e marcador de continuação; conserva a fonte da confirmação no registro. Verifica estilos/pending result nativos antes de outro giro, durante timeout e antes/depois do RPC de rollback.
- Migração não envia novos giros regulares: preserva a contagem confirmada do lote antigo para manter o limite total de dez; pendência antiga de regular não confirmada para sem rollback. Um novo servidor inicia um lote Lucky novo.
- 136 arquivos compilados, 48 checks de loader e 11.337 verificações públicas passaram. Os 497 novos checks incluem 40 cenários com alvo em cada giro 1–10, múltiplos alvos, timeout ligado/desligado e perfil atrasado, além de falhas, reentrância, resultado ilegível e migração. Fluxo real do projeto em PC/mobile verifica saldos Lucky e regular separados.
- Apenas Auto Spin e identificação do relatório mudam entre os módulos. Outros 64 módulos, UI V75, timeout, Auto Receive V74, Auto Shift, TSH, Auto Corner, Score Effect Changer e preferências do Autoexec permanecem.
- Testes locais simulam rede/engine/arquivos; sem garantia absoluta sobre falhas no jogo/executor. Fonte do Autoexec deve carregar a V76 após rejoin; o loader normal agora fornece a V76.

## V75_TESTE — 2026-12-12 — Auto Spin: seleção e timeout, download separado

- Rejoin timeout opcional no mesmo card, desligado por padrão; slider 30–150 s, padrão 60. Após um lote de até dez giros, aguarda antes do par original rollback/rejoin, sem girar uma décima primeira vez e sem bloquear a UI.
- Espera mantém verificação de alvo/slot/estado e permite parada manual; alvo reconhecido cancela rollback. Duração alterada conta do término do lote. Checkpoint persiste a espera, e o marcador de rejoin só é gravado na partida efetiva. Data Rollback manual e payload nativo não mudam.
- Pesquisa de estilos ao digitar; lista não é reconstruída em foco perdido com resultados idênticos, mantém abertura/rolagem, usa Activated para toque/mouse e linhas de 32px em Android/iOS. A opção é restrita ao seletor do Auto Spin; outros dropdowns mantêm seu caminho anterior.
- Alvos lidos diretamente da seleção da UI, eliminando dependência de callback atrasado. O caminho novo mantém rótulos literais, incluindo vírgulas, sem converter texto de exibição em alvos.
- IDs estáveis preservam alvos quando o catálogo renomeia um estilo na sessão ou após rejoin. Recuperação aguarda todos os alvos salvos necessários e preserva uma escolha atual válida diferente do marcador anterior.
- Validação completa: 135 arquivos compilados, 48 checks de loader e 10.832 verificações públicas passaram, incluindo 214 novos checks de timeout/seleção e integração completa da hub em Windows, Android, iOS e Windows com toque.
- 60/66 módulos idênticos à V74. Auto Receive V74, Auto Shift, TSH, Auto Corner, Score Effect Changer, mecanismo de rollback e configuração/Autoexec preservados. Report recebe identificação/caminho V75.
- Engine, toque, arquivos e rede são simulados nos testes. A tela preta de carregamento no executor ainda requer playtest; não foi atribuída com certeza à rapidez do rejoin. TXT separado, sem modificar main/loader normal.

## V74_TESTE — 2026-12-12 — Auto Receive em quedas rápidas, download separado

- Receive já aberto reutiliza a etapa original de colisão nativa no Heartbeat/RenderStepped, sem aguardar outra retomada do task.wait para um contato observado. Preserva o registro da chave, regras de saque/lado/alcance, especiais, payload, animações e encerramento/cooldown da ação original.
- Captura restrita ao estágio da ação automática, com validação de origem e assinatura do callback. Indisponibilidade da API Luau ou incompatibilidade mantém a rotina nativa. Desligamento/cancelamento impede novas leituras e restaura os wrappers depois da conclusão do trabalho pendente.
- Adaptive procura o primeiro contato nativamente elegível dentro do intervalo previsto, mesmo se o toque geométrico inicial for fora do alcance. Cobre bola alta aproximando e esfera ampliada já sobreposta com centro ainda fora do range. Horizonte, volume e duração não foram ampliados.
- Classic conserva sua preparação curta; ambos os modos recebem a leitura adicional da colisão real. Set mantém o slider e Bump a força mínima. Não há envio por previsão isolada.
- 132 arquivos compilados, 48 checks de loader, 10.590 verificações públicas e 5.788 de integração nativa privada passaram. Nova matriz cobre 480 mundos com duas equipes/places, Set/Bump, Classic/Adaptive, queda, diagonal alta, lateral, movimento, giro, esfera ampliada e ausência de duplicação.
- 62/66 módulos idênticos à V73, inclusive Auto Spin/rejoin, Auto Shift, TSH, Auto Corner e Score Effect Changer. Os três módulos de receive mudam funcionalmente; UI Settings recebe identificação/caminho do relatório V74.
- Testes de engine/rede são locais e simulados; ainda requer playtest real no executor. Entrega em TXT separado, sem modificar main/loader normal.

## V73_TESTE — 2026-12-12 — continuação do Auto Spin, download separado

- Continuação gravada no checkpoint antes do rollback/rejoin, incluindo alvos por ID. Sobrevive mesmo se o cliente descarregar dentro de Teleport, antes de a chamada retornar.
- Nova sessão recupera somente o Auto Spin depois da restauração normal das configurações, mesmo com seu toggle salvo desligado. Preserva a seleção atual e usa o checkpoint como recuperação caso a seleção esteja ausente.
- Aguarda o catálogo/seleção antes de retomar. Marcador vinculado ao usuário/jogo e consumido na próxima sessão; parada manual, alvo obtido, falha, pendência incerta e retorno ao mesmo servidor continuam impedindo reinício indevido.
- Lote de até dez giros normais, payload de rollback e fila/preferências do Autoexec preservados. Outros módulos de gameplay e UI V72 intactos; relatório recebe identificação/caminho V73.
- Testes cobrem toggle desligado com alvos preservados, múltiplos rejoins, descarregamento síncrono em Teleport, catálogo atrasado, cancelamento e o serviço real de configuração/fila com outras opções ligadas.
- Entrega somente em TXT separado; fonte de Autoexec deve apontar para o TXT atualizado para usar a correção no próximo lobby. Main/loader normal continuam na V68.

## V72_TESTE — 2026-12-12 — Data/Auto Spin, download separado

- Pesquisa e seletor de estilos visíveis/editáveis enquanto Auto Spin está desligado, incluindo após parar por falta de alvo. Nenhuma ativação é necessária para preparar a seleção.
- Lista nativa de múltipla escolha com scrollbar vertical visível, linhas de 24px e viewport de cinco itens. Pesquisa ignora espaços nas bordas e preserva seleções escondidas.
- Status compacto no próprio card do Auto Spin, com quebra de linhas e altura ajustável; removido o bloco de status que caía no card Data.
- Data Rollback em card de ação compacto, sem linhas vazias de switch/keybind; botão inteiro de 30px. Primeiro clique mostra Confirm rollback; a confirmação de cinco segundos e o payload original foram preservados.
- IDs de configuração e chave de bind do Auto Spin mantidos. Dez giros, parada ao obter alvo, rollback/rejoin, Score Effect Changer e Auto Receive/Heartbeat preservados.
- Testes novos verificam visibilidade real das opções enquanto desligado, abrir/fechar lista, pesquisa, seleção, layout e confirmação nos quatro perfis de plataforma. Ainda requer playtest visual no Roblox.
- Entrega somente em TXT separado; main/loader normal continuam na V68.

## V71_TESTE — 2026-12-12 — Score Effect Changer, download separado

- O efeito selecionado substitui o campo do evento no renderer nativo do próprio ponto. Removidos o disparo de outro HitGround e a observação global de HitIndicator, que sobrepunham o efeito equipado e o escolhido.
- Desligar o changer restaura a função original: o efeito equipado atual volta automaticamente. Não altera o equipamento no servidor. Outros jogadores, bolas fora, previews e replays continuam com seu efeito original.
- Adicionada Search effects no mesmo card. Listas de efeito e pool aleatório em ordem alfabética sem diferenciar caixa, com pesquisa literal e preservação das seleções ocultas. Pool aceita o formato de seleção emitido pela UI nativa.
- Auto Receive e todas as otimizações da V70 preservados. Relatório de desempenho recebe somente identificação/caminho V71.
- Testes incluem efeito/som/indicador únicos com HitGround nativo das duas places, restauração, pesquisa, pool e controles de Windows/Android/iOS/touch. Ainda requer playtest real.
- Entrega em TXT separado; main/loader normal continuam na V68.

## V70_TESTE — 2026-12-12 — Heartbeat restaurado, download separado

- Restaurada a verificação do Auto Receive no Heartbeat junto com RenderStepped, como na V68. Classic e Adaptive aproveitam novamente os dados que chegam entre renders.
- Preservados o planejamento Adaptive/Classic, o cache/filtro geométrico, a supressão de uma nova varredura durante ação pendente e todas as otimizações de UI/mobile da V69.
- Relatório passa a se identificar como V70 e salvar em FalseHub/performance_V70.json. Sem outra alteração de comportamento.
- Testes específicos cobrem informação nova entre fases, Set/Bump, ausência de disparo duplicado e encerramento das conexões. Limites de rede/servidor real ainda exigem playtest.
- Entrega em TXT separado; loader normal e main continuam na V68.

## V69_TESTE — 2026-12-12 — download experimental separado

- Novo Receive timing Adaptive no card existente, com Classic para comparação. A antecedência considera RTT observado, jitter, duração do frame e limite da ação nativa. A preparação usa trajetória e ponto futuro válido; a interação continua exigindo contato real/observado e todas as validações nativas.
- Forecast curto curvo considera gravidade, multiplicador e aceleração expostos pelo controlador. Alvos, Step customizado e jerk usam uma janela conservadora. Não alonga a hitbox nem o cooldown; Set e Bump mínimo mantêm suas cargas.
- Removida a segunda varredura por Heartbeat. O receive é amostrado uma vez na fase RenderStepped da física visual nativa. Uma ação pendente usa seu próprio hitbox sem outra passagem de candidatos.
- Cache de instâncias de partes, atualizado por eventos de geometria; propriedades atuais continuam lidas. Tags da bola usam eventos quando disponíveis. Filtro conservador de distância evita consultas exatas para bolas afastadas sem conceder contato por aproximação.
- UI lê ping e atualiza o texto até 2 Hz, suspende blur oculto e omite seu efeito por padrão em celulares. Landing Marker passa a 10 Hz no mobile; hitbox evita escrita repetida da mesma pose.
- Performance report salva FPS/ping e contadores em FalseHub/performance_V69.json. Testes simulados incluem 15/20/30/60/144/240 FPS e RTT 0/90/180/350 ms, com integração do emissor nativo nos dois places. Sem medição de FPS em aparelho ou aceite de servidor real.
- Auto Shift, TSH, Auto Corner, Data/Auto Spin e loader normal preservados. Versão entregue por link próprio; não publicada no loader normal.

## V68_TESTE — 2026-12-11

- Auto Spin em Main > Data, com toggle nativo da hub, busca e seleção de vários estilos. O catálogo é lido do jogo em execução e inclui os ativos de Common até Secret, sem lista semanal fixa.
- Usa até dez giros normais por lote. Dez resultados sem alvo acionam o Data Rollback existente e rejoin; os alvos e a opção ativa são restaurados para continuar no próximo servidor.
- Ganhar qualquer alvo, inclusive no décimo giro, interrompe os giros e desativa a opção salva antes de qualquer rollback. Usa o resultado final do servidor e os slots reais do jogador, sem confundir nomes da animação com o prêmio.
- Checkpoint com leitura de confirmação antes de cada giro e fila de continuação verificada antes de gastar. A fila compartilha o Autoexec, preservando sua preferência e evitando duplicatas da mesma fonte. Falhas ambíguas, slots trocados/bloqueados e erro de teleporte interrompem o ciclo.
- A busca mantém seleções que estejam escondidas pelo filtro. Essa preservação é opcional no adaptador e só foi ativada para o novo seletor de alvos.
- Data Rollback manual mantém payload e confirmação; cancela a automação antes de executar. Saldo menor que dez termina o lote antecipadamente; saldo inicial zero interrompe sem rejoin. Não há compra de giros nem uso de Lucky Spins.
- Redirection Jump foi revisado, sem causa adicional comprovada para a dependência de Shift relatada. Auto Shift, rotação compartilhada, indicador, TSH, Auto Receive, Auto Corner e loader preservados.
- Testes locais do ciclo, retomada, seleção múltipla, interface Windows/Android/iOS, save e rollback passaram. Playtest real no Roblox/Delta pendente. Evidência e limites em validation/data_spin_v68.json.

## V67_TESTE — 2026-12-11

- Auto Receive ganhou Receive type no próprio card. Set mantém o slider e a força salva; Bump usa sempre carga nativa zero e a hitbox correspondente ao movimento.
- Predict turns adiciona um adiantamento curto para giros contínuos já observados. Usa o rumo real do corpo, com confiança por amostras, rejeição de reversões/saltos e limites de 40 ms/15 graus. Pode ser desligado separadamente.
- A previsão apenas prepara a ação. O contato continua sendo confirmado pela lógica existente; nenhum tamanho de hitbox, cooldown ou regra de alcance foi ampliado.
- Modo e carga são capturados por tentativa. Trocar de modo cancela a ação antiga para impedir mistura entre chaves/hitboxes de Set e Bump. Movimentos manuais preservam sua própria força.
- Testes de quina girando reproduzem a falha com a opção desligada e a recepção com ela ligada, nos dois places e a 30/60/144/240 FPS. Set anterior, UI/config e Bump mínimo também testados. Playtest no Roblox/Delta pendente.
- TSH, Auto Shift, Auto Corner e loader preservados. Evidência e limites em validation/receive_v67.json.

## V66_TESTE — 2026-12-10

- Auto Shift volta ao alinhamento original, uma vez após 30 ms, sem ligar o Shift real nem alterar a câmera. O indicador azul é somente visual.
- Corrigido o conflito em que o callback atrasado ou a posse de rotação do Auto Shift bloqueava Redirection Jump. A habilidade assume aquele salto, incluindo o intervalo em que seu sinal de ativação já foi consumido.
- Suspensão de posse preserva o baseline original; comandos pendentes não reativam o bloqueio. Pulos normais posteriores e desativação restauram a rotação corretamente.
- Cor do indicador acompanha apenas os botões corretos do HUD, com restauração nativa ao desligar, recriar o HUD ou descarregar.
- TSH, Auto Receive, Auto Corner e loader preservados. Testes locais passaram; playtest no Roblox/Delta pendente.

## V65_TESTE — 2026-12-10

- Auto Shift volta à ativação e câmera nativas da V61. A câmera centrada da V63 deixa de atuar; o indicador do jogo continua mostrando o Shift real.
- Desligamento refeito para a aproximação final do chão em descida, com previsão de um frame e confirmação de estado aéreo.
- Na saída de um pulo Strafe, somente a direção interna de movimento do pulo é convertida para a direção equivalente no mundo. O estado Shift passa a falso de verdade, sem interceptar seu getter ou o avaliador de velocidade.
- O latch de movimento usado pelo spike, os tilts, as cargas e o emissor de batidas não são alterados. A proteção temporária de rotação no trecho final libera no término do pulo, em mudança manual ou redirecionamento nativo.
- Um Shift já ligado pelo jogador permanece manual. O bind e os IDs de configuração continuam iguais.
- Auto Receive, Auto Corner, TSH Bar Lock e seu visual da V64 preservados. Testes e limites em validation/shift_v65.json; playtest real pendente.

## V64_TESTE — 2026-12-10

- O TSH Bar Lock normal volta a usar uma animação visual independente no HUD original, com a mola e as regras normais de movimento, parada, virada e pulo do jogo.
- A carga real, as perdas reduzidas e o ganho aéreo permanecem exatamente como na V63. A barra visual pode divergir da carga que o ataque utiliza; a descrição do toggle informa essa diferença.
- A apresentação só escreve o Offset do gradiente da barra TSH. Não muda alvos de carga, saída da mola real, payloads, movimento ou cooldown. Desligar, trocar para Legit ou descarregar a hub remove a apresentação.
- Auto Receive e suas opções não foram alterados nesta versão; proteção para bolas fora e recepção com Bump foram apenas analisadas.
- Validação local e limites em validation/tsh_visual_v64.json. Playtest no Roblox/Delta pendente.

## V63_TESTE — 2026-12-10

- Corrigida a regressão da V62 em que desligar o Shift antes da física trocava a base de movimento de um salto com `State.IsStrafe` ativo. A falha foi reproduzida com os módulos originais dos dois places e podia causar uma virada de 90 graus em um cenário de câmera/personagem desalinhados.
- O Shift visual e seu estado real desligam antes do chão, como solicitado. Somente a chamada original de cálculo de velocidade daquele salto conserva o estado de entrada anterior até a saída nativa. Outros movimentos, UI e câmera continuam vendo o estado real desligado.
- Durante esse curto trecho final, uma posse temporária de `AutoRotate` impede a rotação livre de mudar o rumo do personagem. A posse é liberada antes da saída nativa, ou quando o controle manual assume.
- Auto Shift centraliza a câmera durante sua atuação. A correção neutraliza os dois deslocamentos laterais do Shift nativo, preservando os demais eixos, a orientação, o zoom e o controle real do mouse. Não reescreve o `CFrame` da câmera.
- O contexto original do salto e cenários com movimento lateral, diagonal, câmera girada e modo Strafe foram incluídos na integração. Os métodos originais de câmera também foram exercitados com as duas variantes de tratamento de offset.
- Ativação continua sem a antiga espera fixa de 30 ms. A previsão de desligamento antes de aterrissar permanece, assim como o comando manual e a limpeza de wrappers.
- Loader, IDs e bind `V`, Auto Receive, TSH, Auto Corner e outros 59 módulos existentes preservados. Playtest da V63 em Roblox/Delta continua pendente.

## V62_TESTE — 2026-12-10

- Auto Shift Lock passa a desligar o Shift normal durante a descida, antes de tocar o chão, conforme a nova preferência.
- Uma sondagem independente usa a mesma base dos pés e os filtros nativos de colisão. A profundidade inclui a descida prevista pela velocidade vertical, gravidade e duração do frame. Paredes não são tratadas como chão.
- O desligamento ocorre antes do passo original de física; o resultado da sondagem não altera os dados usados pelo detector de aterrissagem do jogo. Subida, topo do salto e descida longe do chão conservam o Shift ligado.
- Mantida a ativação nativa antes do alinhamento e lançamento, sem restaurar a espera fixa de 30 ms nem forçar `CFrame` ou `AutoRotate` pela feature.
- Saída/cancelamento do pulo, desligamento da feature e remoção do personagem liberam o Shift ainda controlado pela automação. Mudanças manuais e de menus/rodada encerram essa atuação automática para preservar o estado escolhido.
- Testes públicos e integração com os módulos originais de Mouse Lock, pulo, validação e física dos dois places cobrem 30, 60, 144 e 240 FPS. Playtest e latência visual real em Roblox/Delta continuam pendentes.
- IDs e bind `V`, loader, Auto Receive, TSH, Auto Corner e outros 59 módulos de produção preservados.

## V61_TESTE — 2026-12-10

- Auto Shift Lock usa o `MouseLockController:Set(true)` do jogo antes da entrada nativa do pulo, em vez de girar o personagem por conta própria.
- Removida a espera fixa de 30 ms. A ativação acontece antes de o código original alinhar e lançar o personagem; a preparação das dependências ocorre fora do caminho do pulo.
- O Shift normal fica ligado após aterrissar, conforme solicitado. Desativar a automação também preserva o estado selecionado. O comando manual continua funcionando, e outro pulo aceito pode ligar novamente se a automação estiver ativa.
- Preservados o deslocamento de câmera, o indicador e o controle nativos. O Auto Shift deixa de manter um bloqueio próprio de `AutoRotate`; a entrada e a saída originais do pulo controlam a rotação.
- Pulos recusados pelo jogo não acionam o Shift. Limpeza restaura apenas o wrapper instalado pela feature e preserva wrappers posteriores.
- Testado com os módulos originais de pulo e Mouse Lock dos dois places, com limites de engine simulados. Não foi medida a latência visual real no Roblox/Delta; a atualização elimina a espera artificial, sem prometer latência total de zero ms.
- IDs de configuração, bind padrão `V`, Auto Receive da V60, TSH, Auto Corner, loader e demais módulos preservados.

## V60_TESTE — 2026-12-10

- Auto Receive antecipa a preparação do Set pela trajetória prevista e verifica a passagem da bola entre amostras enquanto a hitbox nativa está ativa. Isso cobre contatos muito curtos de diagonais altas que podiam passar entre frames.
- A tentativa deixa de marcar a bola como recebida antes da confirmação local do contato pelo fluxo nativo. Preparações recusadas e ações sem contato podem tentar novamente após os bloqueios normais do jogo.
- Novo slider `Receive Power (%)`, de 0 a 100%, no card do Auto Receive. O valor define a carga nativa do Set, é salvo nas configurações e vale para a próxima ação automática. O padrão é 100%.
- A carga escolhida acompanha tanto o registro da hitbox quanto a recepção pelo emissor original do jogo; não altera a carga de ações manuais.
- Mantidos os limites nativos de distância 3D, lado da quadra, cooldown e estado do jogador. Trocas de posse, teleporte, respawn, desligamento e mudanças de hitbox invalidam trajetórias antigas.
- Fontes, geometria, força, repetição, UI e persistência foram testadas localmente. O fluxo original dos dois places também foi exercitado com um agendador determinístico e limites de engine simulados; isso não substitui o playtest em Roblox/Delta.
- Loader, TSH, Auto Corner e demais módulos de produção preservados. V60 permanece como versão de teste até validação em partida.

## V59_TESTE — 2026-12-07

- TSH Bar Lock passa a manter o `BindToMovement` e a célula `Charge` originais. No chão, o jogo calcula a carga com seu próprio código e seus parâmetros; a rotina de movimento da V58 foi retirada.
- Perdas nativas de movimento são suavizadas, tanto ao virar quanto ao ficar parado. Ainda existe perda real e é possível esvaziar a barra.
- O jogo aceita a nova direção após uma pequena penalidade, podendo voltar a carregar sem precisar perder a barra inteira antes.
- Conforme pedido posterior ao playtest, no ar a barra continua carregando pela mola nativa, inclusive sem teclas de movimento. O alvo aéreo não preenche a saída instantaneamente.
- A tolerância de 120 ms da V58 sai. Parada, salto e aterrissagem seguem os estados do jogo; há apenas o ganho aéreo solicitado.
- Cooldown e saque mantêm seus caminhos nativos. Não há reinicialização do especial nem alteração do payload da batida.
- Tarefas de ganho aéreo são canceladas ao desativar, aterrissar, sacar ou trocar para o Legit. O núcleo Vide dos dois places também foi exercitado em modo estrito.
- HUD usa a carga real. Legit, interface, Auto Receive e demais módulos preservados.
- Versão de teste; falta feedback em partida sobre esta nova abordagem.

## V58_TESTE — 2026-12-07

- TSH Bar Lock normal carrega pela curva e pelos parâmetros nativos do TSH, conforme o movimento real.
- Viradas de direção ou do personagem causam uma perda pequena: por uma janela curta, o alvo fica em 95% da carga real observada, suavizado pela própria mola, com proteção contra perdas repetidas no mesmo frame.
- Ao permanecer parado no chão, a carga real e o HUD descarregam rapidamente pela mola nativa, sem zerar o valor usado pela batida em um único frame.
- Uma tolerância de 120 ms na parada protege a transição para um salto parado. Intenção de pulo, estado do Humanoid e sinais nativos antecipam a proteção; uma tecla de pulo que nunca produz salto não segura a carga indefinidamente.
- No ar é preservada a regra nativa de manter a carga já alcançada. Não há ganho aéreo artificial neste modo.
- A barra visual usa diretamente a carga real do jogo; o módulo de simulação visual independente deixa de ser conectado ao modo normal.
- Saque, cooldown e envio da batida usam os caminhos nativos. Trocas de fase do saque não reinicializam o especial inteiro.
- TSH Bar Lock Legit e os demais módulos de produção preservados. O ID salvo `maxcharge` permanece compatível.
- Validação ao vivo em Roblox/Delta continua pendente.

## V57_TESTE — 2026-12-06

- Auto Receive passa a consultar a colisão da hitbox nativa do Set existente, usando o tamanho e a pose atuais do jogo.
- O Hitbox Expander é considerado pela própria colisão real de `HITBOX.BALL`; desligado, a bola original define o contato.
- Removidos Receive Range e Receive Lead Time. O cooldown e os limites nativos continuam sob controle do jogo.
- Recebe bolas adversárias de spike, bump, block, set e outros movimentos, quando a bola entra no lado válido da própria quadra.
- Filtra por último time/toque e, com múltiplas bolas, pelo ServerId do evento BallTouched. Estados contraditórios não acionam a recepção.
- Mantidos o evento nativo, os flags de envio ao servidor, o toggle, a bind e a inicialização mobile.
- UI em cinza cromado nos textos, bordas, botões, seletores, sliders, binds, notificações e botão mobile. A mudança visual altera apenas cores.
- Demais features, incluindo TSH, Desync, Auto Corner e persistência, preservadas.

## V56_TESTE

Importação inicial do Remix para carregamento por endereço fixo no GitHub.
