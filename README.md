# sterling remix

Hub em Luau com código organizado por módulo e um carregador fixo pelo GitHub.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua"))()
```

Use sempre esse mesmo comando. Quando uma atualização for publicada, a próxima execução
carregará o novo `remix.lua`. Uma sessão que já está aberta continua com o código que carregou.

A versão atual é **V57_TESTE**. O Auto Receive usa a hitbox nativa e a expansão configurada,
sem sliders próprios de range ou lead time, e considera apenas toques adversários.
A UI mantém sua estrutura, com cores em cinza cromado. Veja `CHANGELOG.md`.
O Auto Corner permanece experimental e inalterado da V56. As versões anteriores estão em `versions/`.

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
