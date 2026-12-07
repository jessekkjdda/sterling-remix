# Atualizações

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
