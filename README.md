# sterling remix

Hub em Luau com código organizado por módulo e um carregador fixo pelo GitHub.

Esta pasta contém **V90_TESTE**, preparada sobre a V89 do loader normal.

**Sharp cut e Back corners compartilham os mesmos dois pontos de posição.**
`Target depth` (o antigo Sharp depth), `Line margin` e `Show targets` funcionam nos
dois modos, com os mesmos IDs e valores salvos. A profundidade é medida da rede
até antes da primeira linha de ataque, com margem lateral e tamanho da bola
respeitados. O nome Back corners foi mantido para reconhecer o modo anterior;
seus alvos agora seguem esses controles, em vez de ficarem fixos na última linha.

O Back conserva seu cálculo de trajetória, velocidade estimada/calibrada,
gravidade, escolha de lado e envio original da cortada. Seu tilt continua manual;
`Aim cone` e `Partial assist` continuam específicos do Sharp. A posição reservada
na saída do chão também usa os pontos compartilhados; edições durante o voo valem
no próximo pulo. Sem alinhamento, os controles de posição valem na próxima batida.
Se o cálculo antigo do Back não encontrar trajetória válida para um ponto curto,
ele preserva a batida nativa. Nenhum novo ângulo ou contato é forçado.

Validação: validation/back_targets_v90.json. Engine, controle e servidor simulados;
falta playtest real. O relatório passa a usar performance_V90.json.

O Sharp coordena a direção inicial, o tilt nativo contínuo e o partial equivalente.
Com **Align body on jump** ligado (padrão), mire um dos dois pontos antes de pular.
A rotina de entrada do pulo nativo é chamada uma vez; depois da validação e antes
do lançamento, o corpo alinha a direção horizontal ao alvo. O alvo fica reservado
para esse pulo. A câmera permanece livre e o hub não gira o corpo durante o voo.
Ligar no ar, pulo duplo, validação atrasada ou perder o controle do corpo espera o
próximo pulo no chão. Alterar profundidade/margem durante o voo vale no próximo pulo.
Desligar esse ajuste conserva o caminho anterior para comparação.

O Sharp usa a posição atual da bola e o referencial real do corpo na cortada.
Mudanças de contato, orientação, câmera, carga e tilt invalidam o cálculo guardado
da mesma tentativa; nenhum cálculo de um pulo anterior orienta o próximo.
Com o alinhamento ligado, só aplica soluções com erro **previsto** até0,25stud,
em vez da tolerância anterior de0,6stud. Isso é tolerância matemática do modelo,
não uma medida de precisão no servidor. Os coeficientes das medições TSH continuam
os mesmos e o envio conserva o tilt que o jogo realmente produziu.

Auto Shift mantém seu funcionamento original quando o Auto Corner está desligado.
Durante um pulo alinhado, ambos compartilham a posse da rotação: a virada atrasada
do Auto Shift não sobrescreve o canto nem é repetida ao aterrissar. Redirectional
Jump/Strafe e habilidades de controle aéreo têm prioridade e cancelam a assistência
desse pulo. O Sharp não tenta recuperá-la girando o corpo no ar.

O relatório em **UI Settings > Performance report** salva também o estado do Sharp,
contato, orientação corpo/mira e ponto/erro previstos, em performance_V90.json.
Validação e limites: validation/corner_alignment_v89.json. Falta playtest real
no Roblox/executor para medir o ganho nas cortadas.

A atualização mantém a **UI Winds atual**: mesmas abas, fontes, cores, controles e
estrutura. Os conceitos de redesenho apresentados anteriormente não foram usados
como uma nova interface.

Os cards têm cabeçalho ligeiramente menor e espaço consistente entre controles.
O tamanho aberto é calculado pelas linhas reais, incluindo dropdowns abertos e
campos com título, para que o conteúdo caiba sem ficar colado ou cortado.
Sliders e checkboxes internos ganham espaço de toque no mobile. Os cabeçalhos
compactos de utilidades continuam com seu estilo anterior.

O botão mobile do menu usa agora um pequeno **símbolo geométrico branco**, formado
por dois cantos opostos, com face de40px e área de toque de48px. Toque abre/fecha o
mesmo menu; arrastar reposiciona e salva a posição. Um segundo dedo não interfere,
e esconder/cancelar o gesto não abre nem fecha a UI. A opção Mobile Menu Button e o
arquivo de posição existente continuam os mesmos. O botão aparece em Android/iOS,
sem surgir em um PC apenas porque ele tem tela touch.

Os seletores de **Jersey, Ball e PlayerCard**, incluindo pools aleatórios, têm busca
por nome, resultados alfabéticos e lista com scroll. A busca de Score Effect passa
a atualizar enquanto se digita. Nomes vêm dos metadados já lidos do jogo; os valores
selecionados e salvos continuam sendo os IDs originais. Busca também por ID, ignora
maiúsculas/acentos comuns e mantém escolhas que ficam fora do filtro. A linha No
matches não apaga uma seleção. O texto temporário da busca não vai para o perfil.

As rotinas de hitbox, dash Akari, Auto Receive, Auto Shift e TSH foram preservadas.
O Sharp recebe os ajustes de alinhamento e cálculo descritos acima.
Os corpos que aplicam os visuais também foram preservados; mudam seus seletores.
Testes e limites desta atualização: validation/ui_refinement_v88.json. Engine,
renderização, arquivos e eventos de toque foram simulados; falta playtest no Roblox.


Em `Main > Hitbox Settings`, a hitbox acompanha a peça central nativa da bola,
independentemente de cascas, enfeites e partes que se soltam. Se o centro for
substituído ou demorar a aparecer, o acompanhamento se recupera automaticamente.
Tamanho, cor e IDs das configurações continuam os mesmos. O uso temporário pelo
Silent Spike compartilha o mesmo acompanhamento e restaura a configuração atual.

Em `Main > Movement`, **Akari Dash Aim** cria um botão flutuante compacto **AIM ON/OFF**.
Tocar nele apenas liga/desliga a mira automática; o dash continua no botão original
do jogo, com o controle de carga e o tempo de ativação nas mãos do jogador.
O botão tem face de40px e área de toque de48px, arrasto separado do toque, controle
de um dedo por vez, cancelamento ao perder foco e limites para permanecer na tela.
Arrastar ou cancelar o gesto não troca o estado.

Com AIM ON, a direção inicial do dash especial nativo da Akari é apontada à bola
mais próxima, utilizando seu centro real. O ajuste usa uma cópia do contexto daquela
ativação, antes do movimento original; não gira a câmera nem altera a inclinação
global do personagem. O jogo mantém velocidade, carga, duração, colisões e cooldown.
O dash continua horizontal e mantém sua direção inicial. Não há garantia de alcançar
bolas altas, distantes ou que mudem de trajetória durante o movimento.

A opção depende de suporte do executor à interceptação da função nativa. Sem esse
suporte ou sem encontrar a rotina esperada, a hub avisa e desativa o toggle.
**Akari Dash (Legacy)** conserva o deslocamento antigo com seu ID e bind existentes;
os dois modos são exclusivos para evitar sobrepor o movimento antigo ao dash nativo.
Testes locais e limites estão em `validation/hitbox_akari_v87.json`. Falta playtest
real em Roblox/executor, especialmente para confirmar o suporte no mobile.


Em `Main > Auto Corner`, **Corner target = Sharp cut** mantém dois pontos laterais
entre a rede e a primeira linha de ataque. A câmera escolhe o ponto mais alinhado;
`Aim cone`, `Target depth`, `Line margin` e `Show targets` mantêm seus controles.
`Back corners` usa os mesmos pontos de posição com seu cálculo anterior de batida.

O Sharp usa agora a entrada NATIVA de movimento: o adaptador passa uma direção ao
callback original de `PlayerModule:GetControls().moveFunction`, o mesmo caminho de
WASD/analógico. O jogo recebe `MoveDirection` e sua rotina original de pulo calcula
pose, C0, `Values.TiltDirection` e as chamadas normais de `UpdateTilt`.
A camada artificial em Transform da V85 foi retirada. O hub não substitui a física
de pulo nem a rotina de tilt, não escreve juntas/valores de tilt e não envia teclas
sintéticas. O alinhamento opcional envolve apenas a entrada nativa de validação,
preserva seus argumentos/retornos/erros e é restaurado ao desligar a função.

A direção é contínua, equivalente ao analógico do jogo, para permitir o ajuste de
partial sem girar a câmera do usuário. O planejador escolhe A/D/S+A/S+D/neutro e o
ajuste dentro de `Partial assist`, utilizando tilt/contato relativos ao corpo nativo.
Isso não representa pressionar teclas físicas do sistema operacional.

A preparação acontece em um pulo nativo já levantado, no ar, com corpo e contexto
válidos. Quando a cortada começa, mantém a última direção automática que já havia
sido aplicada. Não troca de tilt no meio do golpe nem injeta uma inclinação nova
ao ligar a opção durante um golpe já iniciado. A interpolação da pose continua
sendo a nativa do jogo.

Na cortada, o hub mantém o `TiltDirection` que o jogo de fato produziu. A previsão
avalia esse vetor fixo e altera apenas LookVector/Direction se encontrar uma solução
segura para o ponto selecionado. Sem entrada nativa disponível, sem preparação ou
sem trajetória prevista segura, o envio original é preservado. Não há fallback de
pose artificial, chave inventada, contato forçado ou Interact adicional.
Enquanto Sharp estiver ligado, sua prioridade de tilt nativo também impede que o
fallback de Sanju/Redirect substitua o tilt em uma tentativa sem solução.

O adaptador deixa a entrada manual passar ao aterrar, morrer, sentar, servir,
receber/usar outra ação, digitar, perder foco ou desativar controles. Redirection
Jump, Air Movement, AutoRotate e modos que usam a direção para controle aéreo têm
prioridade; nesses casos o Sharp suspende sua entrada automática. Desligar/trocar
modo/descarregar restaura a função anterior e a entrada manual mais recente, sem
deixar teclas presas nem sobrescrever um dono de movimento instalado depois.

O diagnóstico no início do card conserva a última tentativa e mostra a previsão
atual. Amarelo significa ponto selecionado; verde indica assistência aplicada a
uma tentativa recente. `Applied` indica mudança de mira no pacote, não confirmação
do servidor ou impacto no alvo.

O modelo continua empírico, de153contatos TSH: carga normal cheia, especial próximo
de zero ou>=95%, potência1.3, gravidade17 e contato no domínio medido. A escolha de
entrada nativa corrige o mecanismo de tilt; não comprova uma taxa real de acerto.
Condições não medidas, como levantamentos em movimento, ainda exigem playtest.

Em `Main > TSH Barlock Minimum`, **Minimum charge (%)** mantém a regra da V84/V85:
carga e perda nativas, leitura/HUD em100% enquanto a fonte nativa alcança o limite,
retorno imediato ao valor nativo abaixo dele. Com95%: nativo96%→100%; nativo94%→94%.
Sem latch ou realimentação da carga. Original, Legit e Minimum continuam separados.

Testes e limites em validation/native_tilt_v86.json e validation/tsh_minimum_v84.json.
O contato é comparado à MESMA entrada manual de movimento: tilt nativo realmente
muda a geometria da hitbox, como ocorre ao apertar WASD. A matriz não compara a
inclinação escolhida a uma postura neutra diferente. Os86contatos da matriz foram
encaminhados uma vez; nenhum contato foi fabricado.
Além dos testes públicos,720comparações privadas executaram o corpo original de
tilt com entradas equivalentes. Engine/interpolação/movimento/rede foram simulados;
nenhum corpo privado foi publicado e ainda falta playtest real em Roblox/executor.

Em `Main > Auto Receive`, **Receive trigger = Range** restaura a preparação por
proximidade e velocidade de aproximação. **Receive Range** ajusta a distância 3D
entre 3 e 50 studs (padrão 20). **Anticipation** ajusta o tempo estimado de chegada
entre 0 e 0,80 s, em passos de 0,01 s (padrão 0,30 s). Dentro de 7 studs, o modo
Range pode abrir imediatamente, respeitando o limite de distância configurado.
Zero desativa a previsão por tempo e conserva essa abertura por proximidade.

Os sliders afetam as próximas tentativas e são salvos pela configuração normal.
Não exigem reexecução. Range não usa a geometria da hitbox para decidir a abertura
nem substitui a antecipação manual por ping/FPS. O contato e o envio da batida
continuam na ação nativa, com suas regras e duração. Set conserva a força escolhida;
Bump usa a mínima. Equipe, último rebatedor e estados de jogo continuam verificados.
Uma ação Range pendente preserva o intervalo mínimo de 0,35 s entre tentativas.

**Receive trigger = Hitbox** mantém a implementação da V81 para comparação.
**Hitbox timing** (Adaptive/Classic) e **Predict turns (Hitbox)** se aplicam somente
a essa opção. O seletor permite comparar sem executar outro script. Trocar o
gatilho cancela a tentativa pendente; editar os sliders preserva a ação já aberta.
Valores altos podem abrir cedo e deixar a janela nativa vencer antes da chegada.
Veja validation/receive_range_v82.json; testes de engine/rede são simulados.

Os arrastes de janela e sliders encerram ao fechar o menu, trocar de aba, perder
o foco, cancelar/soltar o clique ou descarregar a hub. Uma nova interação substitui
a anterior sem deixar conexões órfãs. Toque acompanha o dedo que iniciou o gesto.
Sliders não criam animações nem callbacks repetidos quando o valor permanece igual;
restauração de configurações continua emitindo os valores explicitamente definidos.

Na reprodução local de 100 movimentos do mouse após esconder um slider em arraste,
o trabalho caiu de 100 animações e 100 serializações para zero em ambos. Os testes
usam engine e entradas simuladas; ainda é necessário playtest para confirmar se
isso resolve todas as travadas de câmera relatadas. A UI não altera o bloqueio,
a sensibilidade ou o cursor do mouse. Veja validation/mouse_ui_v81.json.

Score Effect Changer mostra e ordena os nomes `DisplayName` do jogo; a busca aceita
o nome exibido e o ID antigo. Dropdown, seleção aleatória e configurações mantêm os
IDs originais, inclusive quando o nome muda ou contém vírgulas. O catálogo lê os
itens oficiais de tipo ScoreEffect, incluindo efeitos com Handler, atualiza por
eventos quando os módulos chegam e repete dependências que falharam com espera
progressiva. Há botão Refresh effects e rolagem visível. Assets sem item registrado
não são tratados como efeitos selecionáveis. Os dois presets de impacto no chão
continuam disponíveis. A substituição nativa de um único efeito é preservada.

Validação local usa metadados sintéticos e UI simulada em Windows, Android, iOS e
Windows com toque; a contagem privada das places de 29/11 é 185 itens registrados.
Não houve playtest real; a lista acompanha o catálogo disponível no cliente.

Auto Spin agora usa exclusivamente **Lucky Spins**: lê `LuckySpins` e envia
`Roll(true)`, sem recorrer a giros regulares. A seleção e o timeout da V75
permanecem. O ciclo fica serializado até concluir a interpretação da resposta.
Somente o ID final confirmado conta como resultado; entradas intermediárias
da animação não acionam sucesso. Um alvo do pedido ou da seleção atual desliga
a automação antes de persistência/continuação, inclusive no décimo giro.

Verifica estilos do jogo antes de cada chamada e antes/depois do RPC de rollback
para impedir continuação quando um alvo aparecer. Resultado malformado ou ID
desconhecido interrompe o ciclo sem solicitar outro giro/rollback. Uma chamada
já enviada não pode ser desfeita; falhas do servidor/executor e estado externo
impedem prometer uma garantia absoluta em partida. Veja validation/spin_v76.json.

Em `Main > Auto Spin`, **Rejoin timeout** habilita uma espera de **30 a 150 s**
antes do rollback/rejoin automático ao completar o lote. **Timeout (s)** começa
em 60; a opção vem desligada. O status mostra a contagem regressiva sem bloquear
a UI ou enviar mais giros. Desligar Auto Spin cancela; obter qualquer alvo
também impede o rollback. Ajustar a duração usa o instante de fim do lote.
O Data Rollback manual continua com sua confirmação imediata original.

A lista usa ativação de botão para toque/mouse, linhas maiores no Android/iOS,
pesquisa ao digitar e preservação de abertura/rolagem. Perder o foco sem mudar
resultados não recria a linha durante o toque. A automação lê diretamente a
seleção atual; nomes contendo vírgulas não são divididos em alvos inexistentes.
Mudanças de nome no catálogo e após rejoin são recuperadas pelos IDs estáveis,
preservando uma seleção atual válida e aguardando o conjunto salvo carregar.
Veja validation/spin_v75.json para escopo, testes e limites reais.

O Auto Receive já preparado reaproveita a própria etapa nativa de colisão no
Heartbeat e no RenderStepped. O contato real pode ser enviado antes da próxima
retomada do loop nativo, preservando suas verificações, payload, animações e
cooldowns. A captura valida a função de colisão e fica restrita às ações da
automação; movimentos manuais seguem o caminho original. Se a API de inspeção
Luau estiver indisponível ou incompatível, conserva o polling nativo.

No Adaptive, a previsão procura um contato válido dentro do intervalo de
sobreposição, inclusive quando a hitbox ampliada toca primeiro com o centro da
bola ainda fora do alcance nativo. Considera também a sobreposição atual que
ainda não permite receber, sem conceder contato previsto. Classic mantém a
antecedência curta e recebe a melhoria de leitura da ação já preparada.
Veja validation/receive_v74.json para testes e limites.

Auto Spin grava a intenção de continuação e os alvos antes do rollback/rejoin.
Na nova sessão, depois de restaurar as configurações, um marcador válido do
mesmo usuário/jogo religa somente o Auto Spin, mesmo se o toggle geral voltou
desligado. Aguarda o catálogo de estilos antes de retomar; ganhar o alvo,
desligar manualmente ou falhar o rejoin cancela a continuação. As preferências
e a fonte do Autoexec permanecem como estavam. Essa fonte precisa carregar
esta versão para que as correções também estejam presentes após o rejoin. O loader
normal abaixo já fornece essa versão e pode ser usado como fonte do Autoexec.
Veja validation/spin_resume_v73.json para testes e limites.

`Main > Auto Spin` mantém pesquisa, seletor de múltiplos estilos e status visíveis
mesmo com a automação desligada. A lista tem rolagem vertical, scrollbar visível
e linhas maiores; não é preciso ligar o toggle para escolher os alvos. O status
fica no próprio card, sem o bloco vazio em Data. `Data Rollback` usa um card de
ação compacto, com botão de largura inteira e confirmação visível por cinco
segundos. A lógica dos dez giros, alvo, rollback e rejoin é preservada.
Veja validation/data_layout_v72.json para testes e limites da mudança visual.

Em `Visuals > Score Effect`, o changer substitui o efeito no processamento nativo
do seu ponto, sem disparar outro evento HitGround. Ao desligar, volta o efeito
equipado que o jogo informa naquele momento. Outros jogadores, bolas fora,
previews e replays passam pelo processamento original. `Search effects` filtra
os nomes sem diferenciar maiúsculas/minúsculas; as duas listas ficam em ordem
alfabética e preservam as escolhas escondidas pela pesquisa.
Veja validation/scoreeffect_v71.json para testes e limites da mudança.

Para comparar a detecção por hitbox, escolha **Receive trigger = Hitbox** e use
`Main > Auto Receive > Hitbox timing`:
**Adaptive** prepara a recepção com antecedência baseada em ping, duração do frame
e janela nativa. **Classic** conserva a antecedência curta para comparação.

A preparação pode começar antes de a bola alcançar o lado/distância válidos de
contato, desde que a trajetória estimada entre na área de recepção e num ponto
válido. O envio da batida continua exigindo contato atual ou passagem observada,
alcance, lado da quadra e estados nativos. A previsão considera gravidade e
aceleração disponíveis no controlador; movimentos com alvo/curva customizada ou
jerk usam uma janela curta conservadora. Nenhuma janela de ação ou cooldown foi
aumentado. Ping e variação de rede não são convertidos em garantia de recepção.

O Auto Receive volta a verificar no Heartbeat e no RenderStepped, como na V68,
para aproveitar informação nova que chega entre renders. Essa correção vale
tanto para Classic quanto para Adaptive. As outras otimizações da V69 continuam.
Reutiliza a lista de instâncias das partes, acompanha tags por eventos quando
disponíveis e evita a varredura de candidatos durante uma ação já preparada.
Um teste conservador descarta consultas físicas de contato quando todas as
partes estão longe; o contato continua sendo confirmado pela consulta exata.
FPS/ping da UI atualizam até duas vezes por segundo, o blur é omitido por padrão
em celulares e pausa quando oculto, e Landing Marker atualiza a 10 Hz no mobile.

Em `UI Settings > Menu > Performance report > Save`, o relatório fica em
`FalseHub/performance_V83.json`. Ele registra FPS/ping, orçamento de antecipação,
consultas próprias, preparação e contatos locais; duração de callback não mede
GPU ou todo o trabalho assíncrono nativo. Os testes são locais, com rede/engine
simulados; o playtest em partida ainda é necessário. Veja validation/receive_heartbeat_v70.json.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua"))()
```

Use sempre esse mesmo comando. Quando uma atualização for publicada, a próxima execução
carregará o novo `remix.lua`. Uma sessão que já está aberta continua com o código que carregou.

Na **V76_TESTE**, `Main > Data > Auto Spin` usa Lucky Spins
em lotes de até dez. Pesquise em **Search styles**, marque um ou mais **Target styles**
e ligue o toggle. A lista vem do catálogo ativo do próprio jogo, de Common até Secret;
novos estilos aparecem quando estiverem presentes nessa versão do jogo. Filtrar a busca
preserva os alvos já marcados.

Ao ganhar qualquer alvo selecionado, a automação para e desliga o toggle, inclusive
se o resultado vier no décimo giro. Só o resultado final retornado pelo servidor conta;
os nomes da animação não contam como prêmio. Alvos já possuídos também encerram o ciclo.
Dez resultados sem alvo executam o Data Rollback existente e o rejoin automático;
na próxima sessão a hub restaura os alvos e inicia outro lote. Não compra giros nem
usa o saldo regular. Se restarem menos de dez Lucky Spins, termina o lote ao acabar o saldo;
se começar sem nenhum, para.

A continuação exige leitura/escrita de arquivos e `queue_on_teleport` funcional, com
uma fonte da hub atual em `Configs > Autoexec > Script source`. Compartilha a fila com
Autoexec para evitar carregar a mesma hub duas vezes. Os alvos e o toggle usam o save
normal; o checkpoint do lote fica em `FalseHub/style_auto_spin.json`. Erro de resultado
incerto, slot trocado/bloqueado ou falha de rejoin interrompe a automação. Retornar ao
mesmo servidor interrompe o ciclo para evitar rejoins repetidos. O Data Rollback manual
continua com a confirmação de dois cliques e cancela Auto Spin antes de executar.
Veja `validation/spin_v76.json`; o ciclo ainda precisa de playtest no Roblox/Delta.

O Auto Shift Lock voltou ao mecanismo original:
um único alinhamento do personagem à câmera, cerca de 30 ms após o comando de pulo.
Ele não liga o Shift real, não altera a câmera e não desliga um Shift manual.
O ícone nativo fica azul enquanto a automação está ligada, somente como indicação visual.

Redirection Jump tem prioridade: ao detectar a habilidade, o modificador ou o contexto
nativo de redirecionamento, o Auto Shift suspende sua posse de rotação e cancela o
alinhamento pendente daquele salto. O bloqueio permanece mesmo após o jogo consumir o
sinal de ativação. Um novo pulo normal volta a usar o alinhamento original. A suspensão
preserva a rotação original para não prender o personagem após ciclos de habilidade.

O bind padrão continua V. Veja validation/shift_v66.json para testes e limites.
Playtest no Roblox/Delta continua pendente.
Na revisão da V68, não foi encontrada uma causa adicional comprovada para o relato de
Redirection Jump só virar com Shift real. A lógica da habilidade consultada não exige
esse Shift. Auto Shift, indicador e controle compartilhado de rotação foram preservados.

O Auto Receive mantém a recepção por Set e sua preparação por trajetória. Em
`Main > Auto Receive`, o seletor **Receive type** permite escolher **Set** ou **Bump**.
Set continua usando o slider **Receive Power (%)**, com o valor salvo anteriormente.
Bump usa sempre carga nativa zero (a força mínima do movimento), com sua própria
hitbox. A escolha não modifica a força de movimentos manuais. Trocar de modo cancela
a tentativa anterior e respeita o cooldown do jogo.

A opção **Predict turns** adiciona uma previsão curta quando o personagem já está
fazendo um giro contínuo. Ela observa a rotação real do corpo e projeta a passagem
da hitbox para preparar a ação antes de uma quina alcançar a bola. Exige movimento
consistente, descarta reversões, saltos de orientação e dados antigos, e limita o
adiantamento a 40 ms e 15 graus. Desligá-la mantém o caminho anterior de detecção.

A previsão não aumenta a hitbox nem concede contato futuro: o envio continua
exigindo contato atual ou a passagem observada entre amostras, sob as regras nativas.
Alcance, lado da quadra, estados, posse, cooldown, animação e confirmação continuam
valendo. Se o giro parar ou mudar depois da preparação, a previsão pode errar e o
cooldown nativo continua valendo. Veja validation/receive_v67.json. Playtest pendente.

O TSH Bar Lock usa a rotina original do jogo para
carregar no chão e reduz as perdas nas viradas e ao ficar parado. A barra ainda pode
esvaziar. No ar, continua carregando gradualmente pela mesma mola nativa, inclusive
sem movimento; cooldown e saque continuam sob controle do jogo.
Na V64, somente o HUD do Bar Lock normal acompanha as regras visuais originais de movimento, virada, parada, pulo e cooldown. A carga real e as batidas continuam com o funcionamento da V63, por isso a barra visível pode diferir da carga disponível. Desligar o Bar Lock ou trocar para Legit devolve o HUD à carga real. O modo Legit conserva o comportamento anterior.
Veja `CHANGELOG.md` e `validation/tsh_v59.json` para escopo e testes.

A mecânica TSH da V59, a UI cinza cromada e o Auto Corner experimental foram preservados.
As versões anteriores estão em `versions/`. O estado da publicação fica separado em
`validation/published.json`, com a verificação dos arquivos públicos após cada atualização.

## Estrutura

- `loader.lua`: endereço fixo de entrada, diagnóstico de download e fonte padrão do Autoexec.
- `remix.lua`: script completo gerado, executado pelo loader.
- `luau/`: fontes legíveis da inicialização, interface e features.
- `release.json`: versão, módulos e hash do script.
- `tools/build.py`: gera o script completo a partir dos módulos.
- `tools/verify.py`: confere o bundle, compila o Luau e testa o loader.

Para o Autoexec, a fonte inicial é o endereço deste loader. Se já houver uma fonte antiga salva,
use `Configs > Autoexec > Script source` e informe:

```text
https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua
```

## Atualizar

Edite os módulos em `luau/`, gere o bundle e execute a validação antes de publicar os arquivos
juntos no mesmo commit. Preserve os endereços `loader.lua` e `remix.lua`.

```console
python tools/build.py
python tools/verify.py --luau-bin CAMINHO_PARA_LUAU_0.748
```

A validação original da V56 (17.304 verificações) está registrada em
`validation/V56_original.json`. Esse é um registro histórico; os testes de publicação
ficam separados em `validation/github_package.json`.

A interface atual deriva da UI Winds fornecida para o projeto. A reconstrução das features
mantém os módulos e créditos existentes nos arquivos.
