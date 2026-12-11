# Manual — Aetheris

> Não contém segredos: só diz ONDE ficam. RPG 3D de captura de criaturas (Godot 4.3).

## Onde fica cada coisa
- `scripts/core/` regras e dados; `scripts/battle/` batalha; `scripts/world/` mundo; `scripts/ui/` telas.
- `data/` espécies, golpes, áreas e treinadores. `assets/` modelos e áudio (gerados por `tools/`).
- `.github/workflows/app.yml` compila e publica. A chave de assinatura fica no servidor (`/ci/assinatura`).

## Como voltar atrás
- GitHub › Code › Commits › commit culpado › ⋯ › Revert. O número da versão sempre sobe.

## Movimentações importantes
| Data | O que mudou | Onde |
| --- | --- | --- |
| 2026-12-11 | README.md e CLAUDE.md mínimos (padrão da suíte) e Dependabot mensal | `README.md`, `CLAUDE.md`, `.github/dependabot.yml` |
| 2026-12-04 | Marco 3, botão Atualizar e publicação automática | projeto inteiro |
