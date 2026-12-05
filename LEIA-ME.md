# Projeto Aetheris — Marco 3 (0.3.0)

Godot **4.3**, renderizador Compatibility (OpenGL).

## Rodar no Linux
    cd projeto-aetheris
    godot --path . --import          # só na primeira vez
    godot --path .                   # joga
    godot --path . -- --touch        # joga mostrando o joystick
    godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd
    python3 tools/validate_data.py
Se o seu comando for `godot4` ou o nome do arquivo baixado, troque `godot`.
Os testes usam um save separado; o seu não é tocado.
No PC o joystick usa toque; o mouse não o arrasta. Mova com WASD, setas ou controle.

## Validar no editor (F5)
1. Novo Jogo → escolha a criatura → Começar.
2. Ande até as paredes: a câmera não gira e você não cai.
3. Encoste na esfera: batalha. Teste golpe, Cápsula, Tônico, Trocar e Fugir.
4. Encoste no cristal azul: cura, repõe itens e salva.
5. Feche, reabra, toque em Continuar.

## Arquivos
Novos: scripts/ui/TitleScreen.gd, UiKit.gd, scripts/world/HealPoint.gd, tests/run_tests.gd, LEIA-ME.md

- core/DataLoader.gd: valida tipos, status e golpes; descarta registro inválido.
- core/GameState.gd: iniciais, aprendizado de golpes, itens, recriação segura de criaturas salvas.
- core/SaveManager.gd: grava em .tmp, mantém .bak, recupera save corrompido.
- battle/BattleController.gd: troca, tônico, fuga, derrota; sem dependência de UI.
- Main.gd: fluxo título → mundo → batalha e autosave.
- world/PlayerController3D.gd: câmera sem rotação, retorno se cair.
- world/WildCreatureAI.gd: várias espécies, cor própria, reaparece longe.
- ui/HudOverlay.gd e .tscn: HUD de batalha. InputRouter.gd: controle. TouchControls.gd: joystick.
- scenes/main/Main.tscn, scenes/world/CoastalClearing.tscn: telas, paredes, cristal, luz.
- project.godot: Compatibility e paisagem. data/moves: nomes em português.

## Regras que escolhi (mude se quiser)
- Fugir sempre funciona contra selvagens.
- Troca após desmaio é grátis; troca voluntária gasta o turno.
- O cristal repõe até 10 cápsulas e 5 tônicos.
- XP vai para a criatura que finalizou a batalha; captura não dá XP.

## Marco 2: o que entrou
- **Evolução:** pyrovulp, coraltort e floravale (nível 16) e galeroc (nível 20), cada uma com um golpe novo. Visual provisório.
- **Áreas:** Clareira → Bosque dos Sussurros → Falésias de Brasa. Passagem turquesa = aberta; vermelha = fechada.
- **Treinadores:** Nina (clareira), Bruno (bosque) e Dara (falésias).
- **Equipe e caixa:** botão Equipe, fora de batalha. Esc ou o voltar do Android fecha.

### Validar (F5)
1. Botão **Equipe**: ordenar, guardar, retirar e trocar com a caixa.
2. Cone amarelo: batalha com a Nina (sem Cápsula e sem Fugir).
3. Vá à passagem do norte (bosque). A das falésias só abre depois de vencer o Bruno.
4. Chegue ao nível de evolução e vença uma batalha para ver a cena.
5. Feche, reabra e Continuar: área, vitórias e evoluções voltam.

### Regras que escolhi (mude se quiser)
- A evolução é automática, depois da batalha, só para quem está na equipe. Não há cancelar.
- Treinador vencido não repete a batalha. Vitória repõe suprimentos e o XP é 50% maior.
- Perdeu: volta ao último cristal usado (na área dele), com a equipe curada.
- O cristal existe em todas as áreas e também cura a caixa.
- O save do Marco 1 abre normalmente e começa na clareira.

### Onde mexer
- `data/zones`, `data/trainers`, `data/species`: áreas, treinadores, níveis e evoluções.
- Novos: `scripts/world/Zone.gd`, `scripts/ui/TeamScreen.gd`, `scripts/ui/EvolutionScreen.gd`.

## Marco 3: o que entrou
- **Correção importante:** nos Marcos 1 e 2 o ataque falhava (`TurnResolver.gd`, array sem tipo). Corrigido e coberto por teste.
- **Modelos 3D:** 8 criaturas, jogador e 3 treinadores em `.glb`, com idle e walk (`tools/make_models.py`).
- **Batalha:** palco 3D com as duas criaturas, investida, impacto e desmaio.
- **Áudio:** 3 músicas e 10 efeitos originais (`tools/make_audio.py`).
- **Menu e configurações:** volumes e perfil gráfico (Economia, Equilibrado, Bonito). Salvar/Carregar foram para o Menu.
- **Android:** barras do sistema visíveis (sem modo imersivo); voltar abre o menu em vez de fechar.
- **Cenário:** árvores, pedras, grama e transições.
- **Dificuldade:** treinadores com níveis menores (`tools/balance_sim.gd` simula).

## APK e atualização
Cada push na `main` compila pelo GitHub Actions (`.github/workflows/app.yml`) e publica a release `1.N` com `Aetheris.apk`.
A chave de assinatura fica cifrada no servidor da Vetorial Tech (`.github/assinar-apk.sh`); não há chave neste repositório.
No jogo, **Atualizar** procura a versão nova, baixa com barra de progresso, confere o arquivo e instala quando você toca em **Instalar**.
A parte Android do instalador está em `android-extra/` e é encaixada no modelo do Godot por `.github/preparar-android.sh`.

## Pendente
- Teste no aparelho (barras, desempenho, som, Atualizar).
