# Pokyny pro vývoj hry

Uživatel požaduje při vývoji vždy používat **Ponytail**. Použij dostupný workflow tohoto pluginu: nejprve využij existující kód a standardní možnosti Godotu, prováděj malé cílené změny a ověřuj podstatné chování. Nepřidávej závislosti, abstrakce ani nové systémy bez konkrétní potřeby.

Seznam herních úprav zpracovávej v zadaném pořadí: vždy dokonči a ověř jeden bod před implementací dalšího. Pomocné kontroly téhož bodu mohou běžet souběžně.

Při navázání nejprve přečti [docs/NEXT_SESSION.md](docs/NEXT_SESSION.md): obsahuje stav vydání, ověřené limity a návrhy další práce.

## Tým subagentů

Větší úkoly vede `game-lead`. Pokud v daném prostředí subagent nemůže spouštět další subagenty, převezme jeho roli podle `.claude/agents/game-lead.md` hlavní konverzace. Práce se dělí podle dovedností: `simulation-dev` (pravidla, uložení, výkon), `presentation-dev` (obraz, rozhraní, texty), `game-tester` (ověření), `game-reviewer` (nezávislá kontrola) a `game-helper` (jednoduchá práce). Používej nejlevnější model, který úkol zvládne: Haiku na jednoduché a snadno ověřitelné kroky, Sonnet na běžný vývoj, Opus na rizikové změny a kontrolu. Definice jsou v `.claude/agents/`. Commit a push dělá hlavní konverzace.
