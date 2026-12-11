# sterling remix

Hub em Luau com código organizado por módulo e um carregador fixo pelo GitHub.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua"))()
```

Use sempre esse mesmo comando. Quando uma atualização for publicada, a próxima execução
carregará o novo `remix.lua`. Uma sessão que já está aberta continua com o código que carregou.

A versão atual é **V68_TESTE**. Em `Main > Data`, **Auto Spin** usa giros normais
em lotes de até dez. Pesquise em **Search styles**, marque um ou mais **Target styles**
e ligue o toggle. A lista vem do catálogo ativo do próprio jogo, de Common até Secret;
novos estilos aparecem quando estiverem presentes nessa versão do jogo. Filtrar a busca
preserva os alvos já marcados.

Ao ganhar qualquer alvo selecionado, a automação para e desliga o toggle, inclusive
se o resultado vier no décimo giro. Só o resultado final retornado pelo servidor conta;
os nomes da animação não contam como prêmio. Alvos já possuídos também encerram o ciclo.
Dez resultados sem alvo executam o Data Rollback existente e o rejoin automático;
na próxima sessão a hub restaura os alvos e inicia outro lote. Não usa Lucky Spins nem
compra giros. Se restarem menos de dez giros normais, termina o lote ao acabar o saldo;
se começar sem nenhum, para.

A continuação exige leitura/escrita de arquivos e `queue_on_teleport` funcional, com
uma fonte da hub atual em `Configs > Autoexec > Script source`. Compartilha a fila com
Autoexec para evitar carregar a mesma hub duas vezes. Os alvos e o toggle usam o save
normal; o checkpoint do lote fica em `FalseHub/style_auto_spin.json`. Erro de resultado
incerto, slot trocado/bloqueado ou falha de rejoin interrompe a automação. Retornar ao
mesmo servidor interrompe o ciclo para evitar rejoins repetidos. O Data Rollback manual
continua com a confirmação de dois cliques e cancela Auto Spin antes de executar.
Veja `validation/data_spin_v68.json`; o ciclo ainda precisa de playtest no Roblox/Delta.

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
