# IPA Maker

Typ op je iPad mini (iOS 8.4.1) wat je wilt. Jouw Claude schrijft de app in deze repo, GitHub bouwt de .ipa en je iPad installeert hem.

## Eenmalig instellen (op een computer)

**1. Repo.** Deze repo moet **Private** zijn. Je GitHub-sleutel komt in de iPad-app te zitten.

**2. Claude.** Open PowerShell en voer uit (heb je Claude Code nog niet, installeer het dan eerst via https://code.claude.com/docs/en/setup):

    claude setup-token

Zet het token in de repo onder **Settings > Secrets and variables > Actions > New repository secret**, met als naam `CLAUDE_CODE_OAUTH_TOKEN`. Het werkt een jaar.

**3. Sleutel voor de iPad.** Ga naar https://github.com/settings/personal-access-tokens/new

- Repository access: **Only select repositories**, enkel deze repo
- Permissions: **Actions: Read and write** en **Contents: Read-only**

Bewaar hem op dezelfde plaats als geheim met de naam `IPAD_TOKEN`.

**4. De iPad-app.** Ga naar **Actions > IPA Maker voor de iPad > Run workflow**. Download daarna onderaan bij Artifacts `IPA-Maker`, pak de zip uit en installeer de .ipa zoals je andere apps.

## Goed om te weten

- Deel `IPA-Maker.ipa` met niemand: je sleutel zit erin. Kwijt of gelekt? Verwijder de sleutel op GitHub en herhaal stap 3 en 4.
- Alle broncode staat per app in `apps/`. Een app weghalen doe je door zijn map te verwijderen en zijn regel uit `apps/index.json` te halen.
- De regels die Claude volgt staan in `CLAUDE.md`. Pas ze gerust aan.
