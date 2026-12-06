# Atualizações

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
