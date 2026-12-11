#!/usr/bin/env python3
"""Generates FamilyTree/Resources/Localizable.xcstrings from the table below.

Swedish is the source language. Each entry: key -> (Norwegian Bokmål, English).
For keys that are ids (like cousin.female) the Swedish text is given as a third item.
Run: python3 scripts/localization.py
"""
import json
import pathlib
import re
import sys

T = {
    # Relations
    "Du": ("Du", "You"),
    "Släkting": ("Slektning", "Relative"),
    "Mamma": ("Mamma", "Mom"),
    "Pappa": ("Pappa", "Dad"),
    "Förälder": ("Forelder", "Parent"),
    "Mormor": ("Mormor", "Grandma"),
    "Morfar": ("Morfar", "Grandpa"),
    "Farmor": ("Farmor", "Grandma"),
    "Farfar": ("Farfar", "Grandpa"),
    "Morförälder": ("Besteforelder", "Grandparent"),
    "Farförälder": ("Besteforelder", "Grandparent"),
    "Gammelmormor": ("Oldemor", "Great-grandma"),
    "Gammelmorfar": ("Oldefar", "Great-grandpa"),
    "Gammelfarmor": ("Oldemor", "Great-grandma"),
    "Gammelfarfar": ("Oldefar", "Great-grandpa"),
    "Gammelförälder": ("Oldeforelder", "Great-grandparent"),
    "Syster": ("Søster", "Sister"),
    "Bror": ("Bror", "Brother"),
    "Syskon": ("Søsken", "Sibling"),
    "Dotter": ("Datter", "Daughter"),
    "Son": ("Sønn", "Son"),
    "Barn": ("Barn", "Child"),
    "Barnbarn": ("Barnebarn", "Grandchild"),
    "Moster": ("Tante", "Aunt"),
    "Morbror": ("Onkel", "Uncle"),
    "Faster": ("Tante", "Aunt"),
    "Farbror": ("Onkel", "Uncle"),
    "Förälders syskon": ("Forelders søsken", "Parent's sibling"),
    "cousin.female": ("Kusine", "Cousin", "Kusin"),
    "cousin.male": ("Fetter", "Cousin", "Kusin"),
    "cousin.other": ("Kusine/fetter", "Cousin", "Kusin"),
    # Levels
    "Nybörjare": ("Nybegynner", "Beginner"),
    "Rotletare": ("Rotleter", "Root seeker"),
    "Släktspanare": ("Slektsspeider", "Family scout"),
    "Släktdetektiv": ("Slektsdetektiv", "Family detective"),
    "Släktforskare": ("Slektsforsker", "Genealogist"),
    "Släktexpert": ("Slektsekspert", "Family expert"),
    "Släktmästare": ("Slektsmester", "Family master"),
    "Ny nivå: %@!": ("Nytt nivå: %@!", "New level: %@!"),
    "Du är nu nivå %lld": ("Du er nå på nivå %lld", "You're now level %lld"),
    "Snyggt jobbat!": ("Godt jobbet!", "Nice work!"),
    # Badges
    "Första roten": ("Første rot", "First root"),
    "Lägg till din första släkting": ("Legg til din første slektning", "Add your first relative"),
    "Fotograf": ("Fotograf", "Photographer"),
    "Lägg till ett foto": ("Legg til et bilde", "Add a photo"),
    "Tre generationer": ("Tre generasjoner", "Three generations"),
    "Ha tre generationer i trädet": ("Ha tre generasjoner i treet", "Have three generations in the tree"),
    "Berättare": ("Forteller", "Storyteller"),
    "Spara ditt första minne": ("Lagre ditt første minne", "Save your first memory"),
    "Kusinjägare": ("Kusinejeger", "Cousin hunter"),
    "Lägg till en kusin": ("Legg til en kusine eller fetter", "Add a cousin"),
    "Mor och far": ("Besteforeldre", "Grandparents"),
    "Fyll i alla fyra mor- och farföräldrar": ("Fyll inn alle fire besteforeldrene", "Fill in all four grandparents"),
    "Tidsresenär": ("Tidsreisende", "Time traveler"),
    "Hitta någon född före 1950": ("Finn noen født før 1950", "Find someone born before 1950"),
    "Fyra generationer": ("Fire generasjoner", "Four generations"),
    "Ha fyra generationer i trädet": ("Ha fire generasjoner i treet", "Have four generations in the tree"),
    "Storfamilj": ("Storfamilie", "Big family"),
    "Lägg till tio släktingar": ("Legg til ti slektninger", "Add ten relatives"),
    "Släkthistoriker": ("Slektshistoriker", "Family historian"),
    "Spara tio minnen": ("Lagre ti minner", "Save ten memories"),
    "Upplåst! %@": ("Låst opp! %@", "Unlocked! %@"),
    # Quests
    "Lägg till 3 släktingar": ("Legg til 3 slektninger", "Add 3 relatives"),
    "Intervjua en mor- eller farförälder": ("Intervju en besteforelder", "Interview a grandparent"),
    "Ladda upp ett gammalt foto": ("Last opp et gammelt bilde", "Upload an old photo"),
    "Spara 2 minnen": ("Lagre 2 minner", "Save 2 memories"),
    "Veckans uppdrag": ("Ukens oppdrag", "This week's quests"),
    "Märken": ("Merker", "Badges"),
    "%lld av %lld": ("%lld av %lld", "%lld of %lld"),
    "%lld XP kvar till %@": ("%lld XP igjen til %@", "%lld XP to %@"),
    "Högsta nivån!": ("Høyeste nivå!", "Top level!"),
    "%lld dagar i rad": ("%lld dager på rad", "%lld days in a row"),
    "Nivå": ("Nivå", "Level"),
    "Hämta belöning": ("Hent belønning", "Claim reward"),
    "Klart": ("Ferdig", "Done"),
    "OK": ("OK", "OK"),
    # Tabs
    "Trädet": ("Treet", "Tree"),
    "Släkten": ("Slekten", "Family"),
    "Uppdrag": ("Oppdrag", "Quests"),
    "Jag": ("Meg", "Me"),
    # Onboarding
    "Bygg ditt släktträd": ("Bygg ditt slektstre", "Build your family tree"),
    "Upptäck var du kommer ifrån, samla historier och lås upp märken på vägen.": ("Oppdag hvor du kommer fra, samle historier og lås opp merker underveis.", "Discover where you come from, collect stories and unlock badges along the way."),
    "Kom igång": ("Kom i gang", "Get started"),
    "Först lite om dig": ("Først litt om deg", "First, a bit about you"),
    "Du är mitten av trädet. Alla andra kopplas till dig.": ("Du er midten av treet. Alle andre kobles til deg.", "You're the center of the tree. Everyone else connects to you."),
    "Förnamn": ("Fornavn", "First name"),
    "Efternamn": ("Etternavn", "Last name"),
    "Födelseår (valfritt)": ("Fødselsår (valgfritt)", "Birth year (optional)"),
    "Jag är": ("Jeg er", "I am"),
    "Tjej": ("Jente", "Girl"),
    "Kille": ("Gutt", "Boy"),
    "Annat": ("Annet", "Other"),
    "Skapa mitt träd": ("Lag treet mitt", "Create my tree"),
    # Tree screen
    "Hej %@!": ("Hei %@!", "Hi %@!"),
    "Familjen %@": ("Familien %@", "The %@ family"),
    "Mitt släktträd": ("Mitt slektstre", "My family tree"),
    "Trädet är %@ klart": ("Treet er %@ ferdig", "Your tree is %@ complete"),
    "Tomma platser: %lld": ("Tomme plasser: %lld", "Empty spots: %lld"),
    "Visa uppdrag": ("Vis oppdrag", "Show quests"),
    "Lägg till": ("Legg til", "Add"),
    "Lägg till %@": ("Legg til %@", "Add %@"),
    "Zooma in": ("Zoom inn", "Zoom in"),
    "Zooma ut": ("Zoom ut", "Zoom out"),
    "Visa mig": ("Vis meg", "Show me"),
    "Visa hela trädet": ("Vis hele treet", "Show the whole tree"),
    "Gammelföräldrar": ("Oldeforeldre", "Great-grandparents"),
    "Mor- och farföräldrar": ("Besteforeldre", "Grandparents"),
    "Föräldrar": ("Foreldre", "Parents"),
    "row.children": ("Barn", "Children", "Barn"),
    "row.grandchildren": ("Barnebarn", "Grandchildren", "Barnbarn"),
    "Nivå %lld, %lld XP": ("Nivå %lld, %lld XP", "Level %lld, %lld XP"),
    # Person
    "Tillbaka": ("Tilbake", "Back"),
    "Redigera": ("Rediger", "Edit"),
    "Född %@ i %@": ("Født %@ i %@", "Born %@ in %@"),
    "Född %@": ("Født %@", "Born %@"),
    "Från %@": ("Fra %@", "From %@"),
    "barn": ("barn", "children"),
    "syskon": ("søsken", "siblings"),
    "minnen": ("minner", "memories"),
    "Om": ("Om", "About"),
    "Minnen": ("Minner", "Memories"),
    "Släkt": ("Slekt", "Family"),
    "Smeknamn": ("Kallenavn", "Nickname"),
    "Födelseår": ("Fødselsår", "Birth year"),
    "Födelseort": ("Fødested", "Birthplace"),
    "Yrke": ("Yrke", "Job"),
    "Favoritmat": ("Favorittmat", "Favorite food"),
    "Okänt än": ("Ukjent ennå", "Unknown yet"),
    "Intervjua %@": ("Intervju %@", "Interview %@"),
    "Frågor att ställa nästa gång ni ses": ("Spørsmål å stille neste gang dere ses", "Questions to ask next time you meet"),
    "Inga minnen än": ("Ingen minner ennå", "No memories yet"),
    "Spara en historia, ett citat eller något roligt du fått veta.": ("Lagre en historie, et sitat eller noe morsomt du har fått vite.", "Save a story, a quote or something fun you found out."),
    "Ta bort": ("Slett", "Delete"),
    "Lägg till släkting till %@": ("Legg til slektning til %@", "Add a relative to %@"),
    "Lägg till ett minne": ("Legg til et minne", "Add a memory"),
    "Lägg till bild": ("Legg til bilde", "Add photo"),
    # Edit
    "Välj bild": ("Velg bilde", "Choose photo"),
    "Namn": ("Navn", "Name"),
    "Kön": ("Kjønn", "Gender"),
    "Kvinna": ("Kvinne", "Female"),
    "Man": ("Mann", "Male"),
    "Liv": ("Liv", "Life"),
    "Dödsår (om personen inte lever)": ("Dødsår (hvis personen ikke lever)", "Year of death (if no longer alive)"),
    "Varje ifylld uppgift ger 5 XP.": ("Hver opplysning du fyller inn gir 5 XP.", "Each detail you fill in gives 5 XP."),
    "Roliga fakta": ("Morsomme fakta", "Fun facts"),
    "Anteckningar": ("Notater", "Notes"),
    "Ta bort %@": ("Slett %@", "Delete %@"),
    "Ta bort %@?": ("Slette %@?", "Delete %@?"),
    "Minnen och fakta om personen försvinner.": ("Minner og fakta om personen forsvinner.", "Memories and facts about this person will be removed."),
    "Avbryt": ("Avbryt", "Cancel"),
    "Spara": ("Lagre", "Save"),
    "Stäng": ("Lukk", "Close"),
    "Nytt minne": ("Nytt minne", "New memory"),
    "Vad vill du komma ihåg?": ("Hva vil du huske?", "What do you want to remember?"),
    "Skriv svaret här …": ("Skriv svaret her …", "Write the answer here …"),
    # Interview
    "Hur var det att växa upp när du var i min ålder?": ("Hvordan var det å vokse opp da du var på min alder?", "What was it like growing up when you were my age?"),
    "Vad var ditt första jobb?": ("Hva var din første jobb?", "What was your first job?"),
    "Vilken var din favoritlek som barn?": ("Hva var favorittleken din som barn?", "What was your favorite game as a kid?"),
    "Vad är ditt bästa minne från skolan?": ("Hva er ditt beste minne fra skolen?", "What's your best memory from school?"),
    "Hur träffade du din partner?": ("Hvordan møtte du partneren din?", "How did you meet your partner?"),
    "Vilken mat påminner dig om när du var liten?": ("Hvilken mat minner deg om da du var liten?", "What food reminds you of being little?"),
    "Vad tycker du att jag ska veta om vår släkt?": ("Hva synes du at jeg bør vite om slekta vår?", "What do you think I should know about our family?"),
    "Ställ frågorna nästa gång ni ses eller ringer, och spara svaren som minnen. Varje svar ger 25 XP.": ("Still spørsmålene neste gang dere ses eller ringer, og lagre svarene som minner. Hvert svar gir 25 XP.", "Ask the questions next time you meet or call, and save the answers as memories. Each answer gives 25 XP."),
    # Add flow
    "Mor- eller farförälder": ("Besteforelder", "Grandparent"),
    "Moster, faster …": ("Tante eller onkel", "Aunt or uncle"),
    "Mamma eller pappa": ("Mamma eller pappa", "Mom or dad"),
    "Bror eller syster": ("Bror eller søster", "Brother or sister"),
    "Son eller dotter": ("Sønn eller datter", "Son or daughter"),
    "Mormor, farfar …": ("Mormor, farfar …", "Grandma, grandpa …"),
    "Syskon till en förälder": ("Søsken av en forelder", "A parent's sibling"),
    "Barn till moster, farbror …": ("Barn av tante, onkel …", "Child of an aunt or uncle"),
    "Vem vill du lägga till?": ("Hvem vil du legge til?", "Who do you want to add?"),
    "Välj hur personen är släkt med %@.": ("Velg hvordan personen er i slekt med %@.", "Choose how this person is related to %@."),
    "Välj hur personen är släkt med dig.": ("Velg hvordan personen er i slekt med deg.", "Choose how this person is related to you."),
    "Tips: börja nära dig och jobba dig bakåt i tiden.": ("Tips: begynn nær deg og jobb deg bakover i tid.", "Tip: start close to you and work your way back in time."),
    "Fortsätt med %@": ("Fortsett med %@", "Continue with %@"),
    "På vilken sida?": ("På hvilken side?", "On which side?"),
    "Syskon till vem?": ("Søsken av hvem?", "Sibling of whom?"),
    "Barn till vem?": ("Barn av hvem?", "Child of whom?"),
    "Lägg till en moster, faster, morbror eller farbror först.": ("Legg til en tante eller onkel først.", "Add an aunt or uncle first."),
    "Lägg till en förälder först.": ("Legg til en forelder først.", "Add a parent first."),
    "Vad heter personen?": ("Hva heter personen?", "What's their name?"),
    "Du kan lägga till mer fakta och bilder sedan.": ("Du kan legge til flere fakta og bilder senere.", "You can add more facts and photos later."),
    "Lägg till i trädet": ("Legg til i treet", "Add to tree"),
    # Family list
    "Inga släktingar än": ("Ingen slektninger ennå", "No relatives yet"),
    "Lägg till din första släkting så dyker hen upp här.": ("Legg til din første slektning, så dukker hen opp her.", "Add your first relative and they'll show up here."),
    "Sök släkting": ("Søk etter slektning", "Search relatives"),
    "Mor- och farföräldrar och äldre": ("Besteforeldre og eldre", "Grandparents and older"),
    "Föräldrar och deras syskon": ("Foreldre og deres søsken", "Parents and their siblings"),
    "Din generation": ("Din generasjon", "Your generation"),
    "Yngre generationer": ("Yngre generasjoner", "Younger generations"),
    "Inte kopplade till trädet": ("Ikke koblet til treet", "Not connected to the tree"),
    # Profile
    "Nivå %lld · %@": ("Nivå %lld · %@", "Level %lld · %@"),
    "släktingar": ("slektninger", "relatives"),
    "märken": ("merker", "badges"),
    "Språk": ("Språk", "Language"),
    "Appen följer telefonens språk: svenska, norska eller engelska. Du kan välja språk för bara den här appen i Inställningar.": ("Appen følger telefonens språk: svensk, norsk eller engelsk. Du kan velge språk for bare denne appen i Innstillinger.", "The app follows your phone's language: Swedish, Norwegian or English. You can pick a language just for this app in Settings."),
    "Börja om från början": ("Begynn helt på nytt", "Start over"),
    "Ta bort hela trädet?": ("Slette hele treet?", "Delete the whole tree?"),
    "Ta bort allt": ("Slett alt", "Delete everything"),
    "Alla personer, minnen och poäng försvinner. Det går inte att ångra.": ("Alle personer, minner og poeng forsvinner. Det kan ikke angres.", "All people, memories and points will be removed. This can't be undone."),
}

INFO = {
    "CFBundleDisplayName": ("Släktträd", "Slektstre", "Family Tree"),
    "NSPhotoLibraryUsageDescription": (
        "Används för att lägga till bilder på personer i släktträdet.",
        "Brukes for å legge til bilder av personer i slektstreet.",
        "Used to add photos of people in your family tree.",
    ),
}


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def catalog(entries):
    strings = {}
    for key, (sv, nb, en) in sorted(entries.items()):
        strings[key] = {
            "extractionState": "manual",
            "localizations": {"sv": unit(sv), "nb": unit(nb), "en": unit(en)},
        }
    return {"sourceLanguage": "sv", "strings": strings, "version": "1.0"}


def swift_keys(root):
    """Finds localizable string literals in the Swift sources, converted to catalog keys."""
    keys = set()
    pattern = re.compile(
        r'(?:Text|Label|Button|Section|TextField|Picker|SectionTitle\(text:|LocalizedStringKey|'
        r'String\(localized:|confirmationDialog\(Text|prompt: Text|tabButton|stat|fact|field|zoomButton)'
        r'\(?\s*"((?:[^"\\]|\\.|\\\([^)]*\)[^"]*)*)"'
    )
    for path in root.rglob("*.swift"):
        text = path.read_text()
        for match in pattern.finditer(text):
            keys.add(match.group(1))
    return keys


def main():
    repo = pathlib.Path(__file__).resolve().parent.parent
    entries = {}
    for key, value in T.items():
        if len(value) == 3:
            nb, en, sv = value
        else:
            (nb, en), sv = value, key
        entries[key] = (sv, nb, en)
    resources = repo / "FamilyTree" / "Resources"
    (resources / "Localizable.xcstrings").write_text(json.dumps(catalog(entries), ensure_ascii=False, indent=2) + "\n")
    (resources / "InfoPlist.xcstrings").write_text(json.dumps(catalog(INFO), ensure_ascii=False, indent=2) + "\n")

    # Report literals in code that have no translation (interpolations are skipped).
    missing = sorted(k for k in swift_keys(repo / "FamilyTree") if "\\(" not in k and k not in T and k.strip())
    ignored = {"plus", "minus", "scope", "arrow.up.left.and.arrow.down.right"}
    missing = [k for k in missing if k not in ignored]
    if missing:
        print("Missing translations:", *missing, sep="\n  ")
        sys.exit(1)
    print(f"Wrote {len(entries)} strings.")


if __name__ == "__main__":
    main()
