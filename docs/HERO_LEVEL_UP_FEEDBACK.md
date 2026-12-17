# 17/12/2026 — Feedback de evolução em batalha

- Implementado no fluxo compartilhado de progressão: somente aumentos reais de nível iniciam a sequência; o nível lógico, cura, atributos, XP, cooldowns e despertar permanecem inalterados.
- Original PNG da galeria oficial do Studio (`ashen-souls/vfx-2.0/level-up.png`, blob `d703679316bf272cfac1a6bdd2a549559e2b4dcb`) copiado integralmente para o runtime.
- Resource `data/vfx/hero_level_up.tres`: 24 frames de 64 × 96, 24 FPS, 1,0 s (ajuste de ritmo após avaliação visual); alinhado aos pés, segue o herói e reutiliza HeroActionVisuals. Sem loop. Reinício cancela apenas o VFX de evolução anterior.
- Indicador amplia até 140%, troca o texto em 30% da duração e retorna ao tamanho normal. Mantém tooltip imediato, localização e cor do nível 5. Relógio de combate preserva pausa. Evolução durante reposicionamento fica pendente até retorno à arena; VFX interrompido pelo sistema de combate ao retirar/matar a unidade.
- Teste focal adicionado a `tests/hero_progression.gd`: spawn/XP sem level-up, troca no pico, reinício sem sobreposição, salto de níveis e limpeza. Não executado neste ambiente (Godot indisponível). Validação visual e teste F5 pendentes.
