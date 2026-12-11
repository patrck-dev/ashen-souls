---
name: godot-validation
description: Valida a importação e a inicialização headless deste projeto Godot.
---

# Validação do Godot

1. Na raiz do projeto, execute `python tools/validate.py`. Use `--test-input` enquanto a cena demonstrativa e seu teste de movimento fizerem parte do projeto.
2. Confira as etapas de importação e cena. Reporte falhas com a etapa, o diagnóstico e o código de saída. Se aparecer `Safe save failed`, preserve o diagnóstico. A ferramenta já isola os diretórios de configuração e cache do usuário.
3. Para testar a integração do Studio, use a skill original em `.agents/skills/godot-validation/SKILL.md` na raiz indicada por `.studio-path`.
