# Aetheris — notas para quem mexe no código

- Jogo offline em Godot 4.3 (Compatibility/OpenGL). `scripts/core/` regras e dados, `scripts/battle/` batalha, `scripts/world/` mundo, `scripts/ui/` telas; `data/` espécies, golpes, áreas e treinadores; `assets/` modelos e áudio gerados por `tools/`.
- Rodar/testar: veja o LEIA-ME.md (`godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd` e `python3 tools/validate_data.py`). Os testes usam save separado.
- Publicação: `.github/workflows/app.yml` testa, exporta e publica release `1.N` com `Aetheris.apk`; a chave de assinatura fica no servidor (`/ci/assinatura`), nunca no repositório. Repositório público: nunca coloque chave, token ou senha no código.
- Mudança importante: uma linha no topo da tabela do `MANUAL.md`.
