extends RefCounted
const Lang := preload("res://ui/language.gd")
const PLANETS := ["STAMPED MESA","LULLABLOOM","ECHO GLASS","PUNCHCLOCK","HELIUM HEIGHTS","FROSTBITE","YOLK COUNTY","THE FOUNDRY","DROWNED FM","FINE PRINT"]
const TITLES := [
	["Return to Sender","Vissza a feladónak"],["My Large Infant","Az én nagy babám"],
	["The Jury Sings","Énekel az esküdtszék"],["Overtime Machine","Túlóragép"],
	["Loose Change","Aprópénz"],["Soup Below Zero","Fagyos leves"],
	["Poultry in Motion","Csirkerali"],["Warranty Void","Ugrott a garancia"],
	["A Very Local Station","Helyi adás"],["The Last Receipt","Az utolsó nyugta"]]
const JOB := [
	["Gather five runaway letters, then return to the mailbox.","Gyűjts öt szökött levelet, majd térj vissza a ládához."],
	["Lead the calf through three lanterns. Stay within 22 m.","Vezesd át a borjút három lámpán. Maradj 22 méteren belül."],
	["Repeat the glowing notes in order. Interact at each chime.","Játszd vissza a fényeket. Érintsd meg sorban a harangokat."],
	["Race through ten gates. Each one adds four seconds.","Hajts át tíz kapun. Mindegyik négy másodpercet ér."],
	["Jump or hover through the six floating coins.","Ugorj vagy lebegj át a hat lebegő érmén."],
	["Deliver hot soup. Rest at a heater to fill the flask.","Vidd el a forró levest. A melegítőnél feltöltheted a termoszt."],
	["Intercept the six racing hens. Catch them at close range.","Előzd meg a hat futó tyúkot. Kapd el őket közelről."],
	["Protect the kiln from three waves of refund drones.","Védd a kemencét a reklamáló drónok három hullámától."],
	["Ping for a signal. Decode the three buried broadcasts.","Keress jelet. Fejtsd meg a három eltemetett adást."],
	["Break the audit swarm, then pulse the exposed core.","Oszlasd fel a revizorok raját, majd célozd a nyitott magot."]]
# Speaker, English and Hungarian. Each episode has a briefing, a field
# discovery and a payoff. Final verdict is chosen on the last page.
const LINES := [
	[[3,"Good news. I won a house. Bad news. It's our house.","Jó hír. Nyertem egy házat. Rossz hír. A miénket."],
	[0,"Somebody mailed our deed to ten planets. Postage due tomorrow. Yesterday, locally.","Valaki tíz bolygóra postázta a tulajdoni lapunkat. Holnap fizetünk. Helyi idő szerint tegnap."],
	[1,"One envelope has teeth. I'm putting it in the glove box.","Az egyik borítéknak foga van. A kesztyűtartóba teszem."],
	[1,"They're bills for things we haven't done yet!","Ezek számlák olyan dolgokról, amiket még meg sem tettünk!"],
	[2,"Keep the one for the yacht. I have plans.","A jachtét tartsd meg. Vannak terveim."]],
	[[4,"The next creditor is a baby. Its mother says it eats debt.","A következő hitelező egy kisbaba. Az anyja szerint adósságot eszik."],
	[1,"Can we adopt it? Dad would be a buffet.","Örökbe fogadhatjuk? Apa kész svédasztal lenne."],
	[4,"Too fast. Look back. It follows your engine because it sounds like a heartbeat.","Túl gyors. Nézz hátra. A motor hangja olyan, mint egy szívverés, ezért követ."],
	[4,"It ate our late fee. It left the principal.","Megette a késedelmi díjat. A tőkét meghagyta."],
	[3,"I respect a picky eater.","Tisztelem a válogatósokat."]],
	[[2,"Our appeal got a hearing. Literally. It's a choir.","Meghallgatják a fellebbezést. Szó szerint. Egy kórus."],
	[0,"Play their tune back. Don't improvise. Jazz is a felony here.","Játszd vissza a dallamot. Ne rögtönözz. Itt a dzsessz bűntett."],
	[2,"I hear a second voice under the verdict. It sounds like Mom.","Van egy másik hang is az ítélet alatt. Olyan, mint anya."],
	[5,"It's me. I hid an invoice in a high C.","Én vagyok az. A magas C-be rejtettem egy számlát."],
	[4,"You still do that thing where you make everything a performance.","Még mindig mindenből előadást csinálsz."]],
	[[3,"I can beat a time clock. I used to be early to losing jobs.","Legyőzöm a blokkolóórát. A kirúgásról sem késtem soha."],
	[2,"Every gate buys four seconds. For once, Dad, waste my time.","Négy másodperc minden kapu. Apa, most az egyszer húzd az időmet."],
	[3,"Is that my signature on the horizon?","Az ott az én aláírásom a horizonton?"],
	[3,"I remember now. I checked the box for free delivery.","Most már emlékszem. Bejelöltem az ingyenes kiszállítást."],
	[0,"You authorized delivery of the entire street.","Az egész utca kiszállítását engedélyezted."]],
	[[1,"The houses are getting lighter. Our porch just went past the moon.","Könnyebbek a házak. A verandánk most hagyta el a Holdat."],
	[0,"Those gold rings are gravity deposits. Get airborne.","Az aranykarikák gravitációs letétek. Emelkedj fel."],
	[1,"Hey, the rings have people's names on them.","Hé, a karikákon emberek nevei vannak."],
	[1,"I split the gravity with our neighbours. Nobody gets a whole lawn.","Elosztottam a gravitációt a szomszédokkal. Senkinek sem jut egész kert."],
	[0,"That's the most expensive nice thing you've done this week.","Ez volt a legdrágább kedvességed a héten."]],
	[[4,"The clerk froze our assets. He's also freezing. I packed soup.","Az ügyintéző befagyasztotta a számlát. Ő is fázik. Hoztam levest."],
	[5,"I'm asking once. Is the soup a plan or a lunch?","Egyszer kérdezem meg. Ez a leves terv vagy ebéd?"],
	[4,"It's a house call. You remember those.","Ez házi vizit. Emlékszel még rá."],
	[5,"He gave us the password. It was 'please'.","Megadta a jelszót. Az volt, hogy kérem."],
	[4,"You could try that one at home.","Otthon is kipróbálhatnád."]],
	[[2,"Six witnesses. All chickens. All training for a marathon.","Hat tanú. Mind csirke. Mind maratonra készül."],
	[3,"I speak chicken. I was a mascot for three summers.","Beszélek csirkéül. Három nyáron át kabala voltam."],
	[2,"They aren't running away. They're racing you.","Nem menekülnek. Versenyeznek veled."],
	[3,"Every egg has a barcode for the same returns department.","Minden tojáson ugyanaz a visszaküldési vonalkód."],
	[2,"Dad, you translated a barcode. I'm proud and furious.","Apa, lefordítottál egy vonalkódot. Büszke vagyok és dühös."]],
	[[5,"The foundry recycles returned homes into more mailboxes.","Az öntöde a visszaküldött házakból postaládákat gyárt."],
	[0,"Keep that kiln online. I'm printing a spare neighbourhood.","Tartsd működésben a kemencét. Nyomtatok egy tartalék városrészt."],
	[5,"That drone is carrying my childhood bedroom.","Az a drón a gyerekszobámat viszi."],
	[5,"I saved the door. The height marks are still there.","Megmentettem az ajtót. Még látszik, mekkorák voltunk."],
	[4,"Those are mine too. Bring it home.","Azok az enyémek is. Hozd haza."]],
	[[1,"I'm picking up a radio show from the bottom of a dry sea.","Rádióadást fogok egy kiszáradt tenger fenekéről."],
	[2,"Ping the buried tapes. I want to know who sold our address.","Keresd meg a szalagokat. Tudni akarom, ki adta el a címünket."],
	[0,"That's my voice. Don't play the part after the beep.","Ez az én hangom. A sípszó utáni részt hagyd ki."],
	[0,"I sent myself a birthday card. I wanted something in the mail.","Küldtem magamnak egy születésnapi lapot. Vártam már valamit a postán."],
	[1,"Rick. You could've just told me the date.","Rick. Elég lett volna megmondanod a dátumot."]],
	[[0,"One more audit. Then I can erase the whole account.","Még egy ellenőrzés. Aztán törölhetem az egész számlát."],
	[1,"Our street is on that account. So are the people we met.","Az utcánk is rajta van. És mindenki, akivel találkoztunk."],
	[3,"I read the small print. There's another box.","Elolvastam az apró betűt. Van még egy négyzet."],
	[2,"We can cancel the delivery, or make our house a public post office.","Lemondhatjuk a szállítást, vagy nyilvános postát nyitunk otthon."],
	[1,"Either way, Rick gets a birthday card. I'm writing it.","Rick így is, úgy is kap születésnapi lapot. Én írom."]]]
const CHAT := [
	["The garage door still works. That puts us ahead of most universes.","Még működik a garázsajtó. Jobban állunk, mint a legtöbb univerzum."],
	["If my name is on a package, please check if it's breathing.","Ha csomag jön a nevemre, nézd meg, lélegzik-e."],
	["I'm managing the tour. There are no refunds. Especially for family.","Én szervezem a túrát. Nincs visszatérítés. Főleg családnak."],
	["I sorted the coupons by emotional value.","Érzelmi érték szerint rendeztem a kuponokat."],
	["Even a space pilot has to come home for dinner.","Egy űrpilótának is haza kell jönnie vacsorára."],
	["The only thing I miss in orbit is the sound of this fridge.","Csak ennek a hűtőnek a hangja hiányzik az űrben."]]

static func t(en: String,hu: String) -> String:
	return hu if Lang.selected==1 else en

static func title(id: int) -> String:
	return TITLES[id][Lang.selected].to_upper()

static func job(id: int) -> String:
	return JOB[id][Lang.selected].to_upper()
