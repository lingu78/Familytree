# Koppla appen till Apple och TestFlight

Det här behöver bara göras en gång. När det är klart bygger GitHub Actions appen
och laddar upp den till TestFlight automatiskt varje gång något hamnar på `main`.

> Klistra aldrig in nycklarna i chatten. De läggs bara in som hemligheter i GitHub.

## Redan klart
- Apple Developer-konto: team `MKSMHVZ5AM`.
- App-ID `se.linusdolk.familytree` registrerat.
- Appen **Släktträd** skapad i App Store Connect (Apple ID 6845045891, SKU `familytree`, primärt språk svenska).

## 1. Skapa en API-nyckel
1. <https://appstoreconnect.apple.com/access/integrations/api> → **Team Keys**
   (första gången: klicka **Request Access** och godkänn).
2. **+** → Name: `GitHub Actions`, Access: **Admin**
   (Admin behövs för att GitHub ska kunna skapa signeringscertifikat själv).
3. Ladda ner `.p8`-filen. Den kan bara laddas ner en gång, spara den säkert.
4. Notera **Key ID** (står i listan) och **Issuer ID** (står överst på sidan).
5. Gör om `.p8`-filen till base64 i Terminal på Macen:
   ```sh
   base64 -i ~/Downloads/AuthKey_XXXXXXXXXX.p8 | pbcopy
   ```
   Nu ligger texten i urklipp.

## 2. Lägg in hemligheterna i GitHub
<https://github.com/lingu78/familytree/settings/secrets/actions> → **New repository secret**, en i taget:

| Namn | Värde |
|---|---|
| `ASC_KEY_ID` | Key ID från steg 1 |
| `ASC_ISSUER_ID` | Issuer ID från steg 1 |
| `ASC_KEY_P8_BASE64` | base64-texten från steg 1.5 |

Team ID och bundle ID är redan inlagda som standardvärden i koden.

## 3. Kör första uppladdningen
1. <https://github.com/lingu78/familytree/actions/workflows/testflight.yml> → **Run workflow**.
2. När den är grön (ca 10 min) dyker bygget upp i App Store Connect → appen → **TestFlight**
   efter ytterligare 5–15 minuters bearbetning.
3. Under **Internal Testing**: skapa en grupp, lägg till dig själv och installera
   appen **TestFlight** på iPhonen. Där dyker Släktträd upp.

Säg till i projekttråden när steg 2 är klart, så kör jag uppladdningen och fixar det som inte går igenom.
