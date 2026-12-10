# sterling remix

Hub em Luau com código organizado por módulo e um carregador fixo pelo GitHub.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua"))()
```

Use sempre esse mesmo comando. Quando uma atualização for publicada, a próxima execução
carregará o novo `remix.lua`. Uma sessão que já está aberta continua com o código que carregou.

A versão atual é **V64_TESTE**. O Auto Shift Lock, em `Character > Auto Shift Lock`
(bind padrão `V`), liga o Shift Lock normal do jogo na entrada de um pulo aceito.
Ele usa o controlador nativo antes do alinhamento e do lançamento, sem a espera fixa
de 30 ms. Mantém o Shift durante a subida e no topo do salto, e o desliga na descida
quando a sondagem prevê o chão nos próximos frames, antes do contato. Cada novo pulo
aceito pode ligar novamente. Cancelar o pulo ou desligar a automação também libera
o Shift ainda controlado por ela. O comando manual e mudanças nativas de menus/rodada
retomam o controle e são preservados naquele salto.

A V63 corrige a mudança de direção causada pelo desligamento da V62: o último trecho
no ar conserva a base de movimento e a orientação que o salto já tinha até a saída
nativa. A câmera do Auto Shift também fica centralizada, removendo o deslocamento
lateral tanto do Humanoid quanto do Mouse Lock. Comandos manuais retomam o comportamento
normal da câmera. Veja `validation/shift_v63.json` para reprodução, testes e limites.

O Auto Receive prepara o Set pela trajetória da bola
e acompanha os contatos entre amostras enquanto a ação nativa está ativa, para reduzir
as falhas com diagonais altas e rápidas. Uma tentativa recusada pelo jogo pode tentar
novamente; a bola só é marcada como recebida quando o fluxo nativo registra o contato.

Em `Main > Auto Receive`, o slider **Receive Power (%)** escolhe a carga nativa do Set,
de 0 a 100% (padrão 100%). A escolha é salva e vale para a próxima recepção automática;
jogadas manuais mantêm sua própria carga. Os limites de alcance, lado da quadra,
estado do jogador e cooldown do jogo continuam valendo.
Veja `validation/receive_v60.json` para testes e limitações. O playtest em partida está pendente.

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
