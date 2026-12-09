# Koppla appen till Apple och TestFlight

Det här behöver bara göras en gång. När det är klart bygger GitHub Actions appen
och laddar upp den till TestFlight automatiskt varje gång något hamnar på `main`.

> Klistra aldrig in nycklarna i chatten. De läggs bara in som hemligheter i GitHub.

## 1. Apple Developer Program
1. Gå till <https://developer.apple.com/programs/enroll/> och gå med som privatperson
   (kostar 99 USD per år). Godkännandet kan ta upp till ett par dygn.
2. När kontot är aktivt: öppna <https://developer.apple.com/account> → **Membership details**
   och kopiera ditt **Team ID** (10 tecken).

## 2. Registrera appens ID
1. <https://developer.apple.com/account/resources/identifiers/list> → **+** → **App IDs** → **App**.
2. Description: `Slakttrad`. Bundle ID: **Explicit**, `com.lingu78.familytree`.
   (Vill du ha ett annat ID? Använd det och lägg in det som variabeln `APP_BUNDLE_ID`, se steg 5.)
3. Klicka **Continue** → **Register**. Inga extra funktioner behövs just nu.

## 3. Skapa appen i App Store Connect
1. <https://appstoreconnect.apple.com/apps> → **+** → **New App**.
2. Platform: iOS. Name: det namn appen ska ha i App Store (måste vara unikt, går att ändra senare).
   Primary language: Swedish. Bundle ID: det från steg 2. SKU: t.ex. `familytree`.
   User access: Full Access.

## 4. Skapa en API-nyckel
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

## 5. Lägg in hemligheterna i GitHub
<https://github.com/lingu78/familytree/settings/secrets/actions> → **New repository secret**, en i taget:

| Namn | Värde |
|---|---|
| `ASC_KEY_ID` | Key ID från steg 4 |
| `ASC_ISSUER_ID` | Issuer ID från steg 4 |
| `ASC_KEY_P8_BASE64` | base64-texten från steg 4.5 |
| `APPLE_TEAM_ID` | Team ID från steg 1 |

Om du valde ett annat bundle ID: fliken **Variables** → `APP_BUNDLE_ID` = ditt ID.

## 6. Kör första uppladdningen
1. <https://github.com/lingu78/familytree/actions/workflows/testflight.yml> → **Run workflow**.
2. När den är grön (ca 10 min) dyker bygget upp i App Store Connect → appen → **TestFlight**
   efter ytterligare 5–15 minuters bearbetning.
3. Under **Internal Testing**: skapa en grupp, lägg till dig själv och installera
   appen **TestFlight** på iPhonen. Där dyker Släktträd upp.

Säg till i projekttråden när steg 5 är klart, så kör jag uppladdningen och fixar det som inte går igenom.
