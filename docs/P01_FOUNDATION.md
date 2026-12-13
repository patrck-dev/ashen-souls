# Fundação P01 · Localização e validação manual

## Localização

As traduções são arquivos gettext `locale/en.po` e `locale/pt_BR.po`, registrados em `project.godot` com fallback `en`. A seleção inicial usa inglês quando a preferência não existe ou não é reconhecida. `pt-BR` é o código de referência e `pt_BR` é o locale normalizado da Godot. A preferência `[language] locale` fica no mesmo `ConfigFile` das opções de vídeo. Escolher idioma não altera o perfil de progressão.

- Use chaves semânticas em maiúsculas e com sublinhado. `UI_SETTINGS` é uma ação de interface, `RESULT_VICTORY` é um estado apresentado e `HERO_KNIGHT_NAME` é um nome de apresentação. A convenção se estende a `ENEMY_<ID>_NAME`, `BOSS_<ID>_NAME` e `<DOMÍNIO>_<ID>_DESCRIPTION` quando houver consumidores.
- Adicione o texto de referência ao inglês e a revisão brasileira ao segundo arquivo. Para texto estático de controles Godot, use a chave no campo de texto. Para apresentação dinâmica, use `tr()` e `String.format()` com nomes como `{level}`, ou `tr_n()` com as formas plurais do catálogo.
- Traduza frases completas e mantenha os placeholders nas duas versões. O plural é calculado pelo catálogo, não concatenado pelo consumidor. Chaves sem tradução em ambos os idiomas ficam visíveis como chaves, o que permite identificá-las. IDs, seeds, raridades, espécies e registros de save continuam independentes dos textos.
- A cobertura inicial inclui Settings, ações de navegação, nomes dos 14 heróis nas fichas e resultados, quantidades de reserva e mensagens de gravação. O restante da interface e dos dados de conteúdo ainda contém textos legados.
- Na P13, ampliar em etapas o catálogo para `es-ES`, `es-419`, `fr`, `zh-Hans`, `zh-Hant`, `de`, `ru`, `it`, `pl` e `tr`. Validar os códigos efetivos na Godot, em especial as variantes de espanhol e chinês, e só disponibilizar locales completos. Validar fallback de fontes latinas, cirílicas e CJK, licenças, pluralização, expansão de texto e quebra de linha. Cinzel e Alegreya continuam sendo as fontes do tema atual.

## Playtest manual do v4 descartável

Na raiz do projeto, abra uma sessão PowerShell que possa ser fechada após o teste. Os caminhos de configuração e progresso ficam contidos no novo diretório temporário. O launcher usa a mesma cena inicial e recusa um `user://` fora de `ASHEN_FIXTURE_ROOT`. Reinicie com o mesmo diretório e ID para testar recarga. Um ID diferente cria outro perfil.

```powershell
$studioDir = Resolve-Path (Get-Content .studio-path)
$godotPath = (Get-Content (Join-Path $studioDir 'config/tools.local.json') | ConvertFrom-Json).godot
$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ('ashen-p01-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixtureRoot | Out-Null
$fixtureId = [guid]::NewGuid().ToString('N')
$env:ASHEN_FIXTURE_ROOT = $fixtureRoot
$env:APPDATA = $fixtureRoot
$env:LOCALAPPDATA = $fixtureRoot
$env:XDG_DATA_HOME = $fixtureRoot
$env:XDG_CONFIG_HOME = $fixtureRoot
$env:XDG_CACHE_HOME = $fixtureRoot
& $godotPath --path . --script res://tools/playtest_v4.gd -- --p01-3-test "--fixture-id=$fixtureId"
```

O console mostra o caminho exato de `profile.json` e das configurações. Confira que ambos começam com `$fixtureRoot`. Abra Settings, troque o idioma, reserve um pacote, complete a preparação e inicie uma partida. Deixe a torre cair para conferir o crédito terminal, feche o jogo e execute novamente a última linha. Verifique o idioma, saldo e loja do próximo ciclo. No JSON de teste, compare `run_id`, `terminal_receipt` e `species_totals`. Uma execução em combate interrompida antes do resultado retorna à última reserva gravada e não credita a simulação descartada. Para conferir v3, em uma nova raiz descartável execute o jogo normal sem script de fixture. Feche o shell usado para o teste para descartar suas variáveis de ambiente.

## Benchmark manual reproduzível

1. Na build debug, abra **Hero Lab → Performance → Combate com inimigos comuns**. Fixe resolução, VSync, seed 704, equipe, velocidade 1× e formação. Ligue colisão mútua, E08.1, ataques, skills, ataque da torre e reposição. Use Druid e Alchemist para observar áreas persistentes.
2. Rode 100, 200 e 500 comuns em casos separados. Use **F3** e o painel de Performance para registrar FPS e população. Em uma execução separada com o Profiler do editor, anote frame time quando disponível, queda de FPS sob áreas, duração e intervalo real de vivos. Separe o trecho com equipe viva de períodos de cerco. Documente hardware, build e duração.
3. Para o mapa de deduplicação, compare duas amostras no mesmo cenário contínuo com reposição. Pause a medição de desempenho e use o depurador com breakpoint em `RunProgress.record_kill` para inspecionar o tamanho de `_kills`. Registre junto a duração e o total de baixas. Retire o breakpoint antes de medir FPS.
4. No perfil v4 descartável, faça um encerramento de derrota e registre no Profiler o tempo inclusivo de `GameSession._on_run_finished` e `_write_test_snapshot`, quando disponível. Registre quantidade de espécies e tamanho do JSON. Use a mesma configuração para comparar nova tentativa após uma falha de gravação apenas se houver uma fixture controlada. Não extrapole essa latência para outros dispositivos.

A fundação acrescenta recursos de espécie compartilhados na carga, mapas em memória e uma gravação terminal de perfil experimental. O custo das traduções fica nas telas e nos eventos de troca de idioma. A meta de 500 comuns a 60 FPS em combate completo ainda precisa de medição comparável. Para contexto histórico, veja [Hero Lab](HERO_LAB.md) e [auditoria P00](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/relatorios/p00-auditoria-tecnica.md).

## Registros de escopo

A E11 foi aprovada e a referência antiga de `enemy.tscn` foi corrigida. A instrução estática em `AGENTS.md` antecede o runtime animado que o desenvolvedor aprovou e que a P01.4 manda preservar. A atualização da regra operacional geral fica como pendência documental do projeto. Nenhuma mudança de animação ou efeito integra esta entrega.

