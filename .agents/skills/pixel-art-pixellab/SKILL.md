---
name: pixel-art-pixellab
description: Gera e edita imagens-base de pixel art com PixelLab Pro Flash, controla a franquia e prepara os resultados para o pipeline do Studio.
---

# PixelLab Pro Flash

Use exclusivamente Pro Flash para geração e edição generativa de imagens-base. Use 64×64 pixels nativos para personagens e inimigos por padrão. Escolha outras dimensões conforme a direção artística e a necessidade do asset. Para sprites isolados, configure fundo transparente conforme o catálogo. Preserve os PNGs originais e amplie previews apenas por nearest neighbor.

PixFlux, BitForge, Pixen, Pro convencional, ImageGen ou qualquer substituição do modelo exigem autorização explícita. Se a ferramenta Pro Flash necessária estiver indisponível, pare e informe o bloqueio. A rotação V3 interna às ferramentas oficiais Pro Flash é permitida. Modelos especializados de animação exigem benchmark autorizado e aprovação separada antes do uso em produção.

## Catálogo e orçamento

Descubra as ferramentas no namespace MCP `pixellab`. Confirme nomes, parâmetros e capacidades pelo catálogo e por `search_help` para a ferramenta específica. Consulte `get_pro_flash_capabilities` para dimensões e estimativa de custo da operação, considerando direções e reaproveitamento da base.

O plano Tier 2 — Pixel Artisan inclui 5.000 gerações por ciclo. Consulte `get_balance` antes e depois de cada lote autorizado. Respeite o orçamento da tarefa e solicite aprovação se ele estiver ausente ou se o custo for indeterminado. Só execute quando couber na franquia e no orçamento autorizados e for possível evitar cobrança adicional. Não use créditos monetários, compre créditos ou altere assinaturas. Registre gerações consumidas pelo recibo quando disponível. Uma chamada pode consumir várias gerações e o saldo pode incluir atividade de outros lotes.

## Produção e recuperação

1. Gere uma única base com `create_image_pro_flash` ou recupere uma base aprovada. Use `edit_image_pro_flash` ou `inpaint_image_pro_flash` para edição generativa conforme o catálogo. Reaproveite referências e IDs existentes. Não regenere assets aprovados sem necessidade nem repita automaticamente gerações rejeitadas.
2. Obtenha aprovação da base antes de gerar rotações, variações ou animações. Use `create_character_pro_flash` e `create_object_pro_flash` com a base aprovada, preferindo o identificador reutilizável aceito pela ferramenta. Evite a criação embutida de uma nova base junto com rotações. Reaproveite Character ID ou Object ID existentes quando já houver um asset correspondente.
3. Guarde o Job ID e os IDs retornados. Recupere imagens com `get_image` e consulte personagens e objetos com `get_character` e `get_object`. Aguarde a conclusão, confira o status e salve os PNGs originais localmente em `assets/source/`, usando o resultado ou o download retornado. Mantenha derivados e previews em caminhos separados.
4. Use [pixel-art-pipeline](../pixel-art-pipeline/SKILL.md) para executar `tools/art_pipeline.py` no Studio. Em jogos gerados, localize a raiz do Studio via `.studio-path`. Use `validate --size 64x64` para bases de tamanho padrão ou informe a dimensão esperada. Confira também a transparência efetiva do fundo, a integridade dos PNGs, a paleta, a silhueta e a consistência entre direções e quadros. Converta os PNGs para Aseprite com `to-aseprite` e use Aseprite e Python para edição técnica, exportação e validação. Recursos procedurais determinísticos continuam permitidos para texturas simples, protótipos e recursos técnicos quando solicitados.

## Registro local

Mantenha um `pixellab.json` junto dos originais de cada asset ou conjunto relacionado. Use caminhos relativos à raiz do projeto. Adicione uma entrada por operação, com os valores efetivos. Omita campos indisponíveis ou use `null`. Registre Pro Flash na base e V3 interno nas rotações quando aplicável. Registre os saldos em gerações da franquia. Exclua tokens, credenciais e URLs autenticadas, inclusive de parâmetros e referências.

```json
{
  "asset_id": "guardiao",
  "approval_status": "pending",
  "operations": [
    {
      "model": "PixelLab Pro Flash",
      "mcp_tool": "create_image_pro_flash",
      "prompt": "Guardião da floresta em pixel art",
      "parameters": { "width": 64, "height": 64 },
      "dimensions": { "width": 64, "height": 64 },
      "job_id": null,
      "source_image_id": null,
      "character_id": null,
      "object_id": null,
      "reference_image": null,
      "generations_used": null,
      "balance_before": null,
      "balance_after": null,
      "files": ["assets/source/guardiao/base.png"],
      "approval_status": "pending",
      "animations": [],
      "directions": []
    }
  ]
}
```
