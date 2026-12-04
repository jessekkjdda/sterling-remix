# Manutenção do sterling remix

- O script de entrada publicado é `loader.lua`; seu endereço deve permanecer estável.
- O código de funcionalidades deve ser editado nos módulos `luau/`. Gere `remix.lua` com
  `python tools/build.py`; não edite o bundle manualmente.
- Preserve a inicialização mobile e o formato atual das configurações ao alterar outras partes.
- Antes de publicar, use `python tools/verify.py --luau-bin <diretório>` e execute os testes
  relevantes da funcionalidade alterada. Registre o que foi testado e as limitações reais.
- Ao entregar uma atualização solicitada, publique loader, bundle, fontes e metadados de forma
  consistente no mesmo commit; confira o conteúdo raw servido pelo GitHub depois do envio.
- `validation/V56_original.json` é evidência histórica, não uma execução nova dos testes.
- Não inclua dumps de places, anexos de chats, dados pessoais, tokens ou ambientes locais.
- V56_TESTE continua identificada como teste até haver validação específica que sustente mudar isso.
