# PLAN B — Meta, priča, prodavnica i Payten plaćanje (grana `feat/meta`)

> **Za Claude koji ovo izvršava:** radiš sa Developerom B. Prvo pročitaj `docs/00_PROCES_I_UGOVORI.md` (ugovori, zone, raspored).
> Tvoj posao je **sve oko jezgra igre**: backend za plaćanje (Payten), prodavnica skinova u igri, tok igre (naslov → uvod → sobe → kraj → špica), HUD, pauza, priča (uvodni tekst, poruke na zidovima, pikselasti original, dva kraja), efekti i zvuk.
> Jezgro igre (mreža, kamenje, okretanje, undo, zmija) **nije tvoje** (Developer A). Ti slušaš `EventBus` signale i koristiš `LevelAPI` iz ugovora.
> Developer B nema puno iskustva sa backendom i Godot-om: radi u malim koracima, objasni svaki novi pojam jednom rečenicom, posle svakog koraka nešto mora da radi i da se vidi, i commit-uj.

---

## 0. Tvoja zona (smeš da menjaš)
`backend/*`, `scenes/main.tscn`, `scenes/ui/*`, `scenes/story/*`, `scripts/autoload/{save_data,skins,shop_service,audio,texts}.gd`, `scripts/ui/*`, `scripts/story/*`, `scripts/fx/*`, `shaders/*`, `data/texts.json`, ubacivanje UI/zvuka/fontova/skinova iz `assets/`.
Ne diraj: `scenes/level/*`, `scripts/sim/*`, `scripts/level/*`, `levels/*.txt`. Treba ti nešto od A → napiši mu tačno šta (funkcija, signal, parametri).

**Šta A čeka od tebe:** `Skins` API (ugovor 7.3) odmah radi kao stub iz bootstrap-a; pravi `Skins` do sync-a 1 (h12). Ništa drugo A ne blokira.

---

## 1. Kako plaćanje radi (slika celog toka)

Payten (PDF str. 4) **ne podržava CORS i dozvoljava samo server–server komunikaciju**, a lozinka trgovca ne sme da bude u igri (svako bi mogao da je izvuče iz `.exe`). Zato:

```
Igra (Godot)          Naš backend (Node)                 Payten
    | POST /api/purchase  |                                   |
    |-------------------->| SESSIONTOKEN (sa lozinkom)        |
    |                     |---------------------------------->|
    |                     |<---------- sessionToken ----------|
    |<-- paymentUrl ------|                                   |
    | OS.shell_open(paymentUrl) -> browser -> Payten HPP strana (unos kartice, 3D Secure)
    |                     |<-- browser se vraća na RETURNURL (rezultat plaćanja)
    |                     | proveri, upiši PAID, dodeli skin  |
    | GET /api/purchase/:id (svake 2 s)                       |
    |<-- { status: PAID } |                                   |
    | GET /api/entitlements/:playerId -> otključaj skin       |
```
- **HPP** (Hosted Payment Page) = Payten-ova strana za unos kartice. Mi nikad ne vidimo broj kartice. Najjednostavnije i najbezbednije, zato ne radimo CSE (enkripcija u browseru, PDF str. 12–16).
- **Igra nikad sama ne odlučuje da je plaćeno.** Uvek pita backend.

### Podaci iz PDF-a (str. 5)
- API URL: `https://entegrasyon.asseco-see.com.tr/msu/api/v2`
- HPP URL: `https://entegrasyon.asseco-see.com.tr/chipcard/pay3d/` + `sessionToken`
- Kredencijali: `MERCHANT` = „MERCHANTNAME“ iz PDF-a, `MERCHANTUSER` = „MERCHANTUSERNAME“, `MERCHANTPASSWORD` → **samo u `backend/.env`, nikad u git, nikad u Godot.**
- Test kartica: MC `5200190005138652`, ističe `12/40`, CVV `000`.
- Portal (pregled transakcija, korisno za debug i za pokazivanje žiriju): link i login su u PDF-u. **Nikad se ne loguj na portal API kredencijalima: nalog se automatski blokira.**
- Valuta uvek `RSD`. Zahtevi su `POST` sa `application/x-www-form-urlencoded`, odgovori su JSON; `responseCode == "00"` = uspeh, inače postoje `errorCode` i `responseMsg`.
- Puna API specifikacija: `https://www.merchantsafeunipay.com/msu/api/v2/doc` (tu proveri tačan format `AMOUNT` i parametre za `QUERYTRANSACTION`).

---

## 2. Redosled rada

### Blok 1 (h1–4): Backend kostur + prvi SESSIONTOKEN
**Zašto prvo:** spoljni API je najveći rizik (pogrešan parametar, blokiran nalog, mreža na hakatonu). Problemi se otkrivaju odmah, dok ima vremena.

1. `backend/`: `npm init -y`, `npm i express dotenv`. Node 20+ ima ugrađen `fetch`.
2. `backend/.env.example` (commit) i `backend/.env` (ne commit-uje se):
   ```
   PORT=3000
   PUBLIC_BASE_URL=http://localhost:3000
   PAYTEN_API_URL=https://entegrasyon.asseco-see.com.tr/msu/api/v2
   PAYTEN_HPP_URL=https://entegrasyon.asseco-see.com.tr/chipcard/pay3d
   PAYTEN_MERCHANT=
   PAYTEN_MERCHANT_USER=
   PAYTEN_MERCHANT_PASSWORD=
   ```
3. Struktura:
   ```
   backend/
     src/server.js     # Express rute
     src/payten.js     # paytenCall(params), createSession(order), (kasnije) mitSale(...)
     src/store.js      # čitanje/pisanje backend/data/orders.json i players.json
     src/catalog.js    # skinovi i cene (JEDINI izvor cena)
     data/             # .gitignore
   ```
4. `payten.js`:
   ```js
   export async function paytenCall(params) {
     const body = new URLSearchParams({
       MERCHANT: process.env.PAYTEN_MERCHANT,
       MERCHANTUSER: process.env.PAYTEN_MERCHANT_USER,
       MERCHANTPASSWORD: process.env.PAYTEN_MERCHANT_PASSWORD,
       ...params,
     });
     const res = await fetch(process.env.PAYTEN_API_URL, {
       method: "POST",
       headers: { "content-type": "application/x-www-form-urlencoded" },
       body,
     });
     const json = await res.json();
     console.log("[payten]", params.ACTION, json.responseCode, json.responseMsg ?? "", json.errorCode ?? "");
     return json;
   }
   ```
   Nikad ne loguj ceo `body` (u njemu je lozinka).
5. `createSession(order)`: poziv po uzoru na PDF str. 6:
   ```js
   ACTION: "SESSIONTOKEN",
   SESSIONTYPE: "PAYMENTSESSION",
   CUSTOMER: order.playerId,
   MERCHANTPAYMENTID: order.id,        // jedinstven, MAX 20 znakova (ograničenje Raiffeisen, PDF str. 4)
   AMOUNT: order.amount,               // format proveri u API doc (npr. "199.00")
   CURRENCY: "RSD",
   CUSTOMEREMAIL: order.email, CUSTOMERNAME: order.name, CUSTOMERPHONE: order.phone,
   RETURNURL: `${process.env.PUBLIC_BASE_URL}/api/payment/return`,
   SESSIONEXPIRY: "1h",
   EXTRA: encodeURI(JSON.stringify({ SALE: "YES" })),   // EXTRA mora biti URL-enkodovan (PDF str. 5)
   ```
   Odgovor sadrži `sessionToken`; URL za plaćanje je `${PAYTEN_HPP_URL}/${sessionToken}`.
   ID porudžbine: npr. `"SF" + Date.now().toString(36) + 4 nasumična znaka` (ispod 20 znakova).
6. Test skripta `node src/try-session.js` napravi sesiju i ispiše URL. Otvori ga ručno, plati test karticom, pogledaj transakciju na portalu.

**Gotovo kad:** plaćanje test karticom prođe na Payten strani i vidi se na portalu.
**Ako ne radi:** proveri da li je `EXTRA` dvostruko enkodovan (probaj i bez `encodeURI`), format `AMOUNT`, da li su ime/email popunjeni. Ako se zaglaviš > 1 h, piši podršci: `rs.support.msu@payten.com` (PDF str. 1) i pitaj organizatore na licu mesta.

### Blok 2 (h4–8): Povratak sa plaćanja, porudžbine, otključavanje
1. `catalog.js`:
   ```js
   export const SKINS = {
     default: { name: "Istraživač", price: 0 },
     gold:    { name: "Zlatni",      price: "199.00" },
     neon:    { name: "Neon",        price: "149.00" },
     // konačni spisak i cene: odluka tima do h18
   };
   ```
2. `store.js`: dva JSON fajla. `orders`: `{ id, playerId, skinId, amount, status: "PENDING"|"PAID"|"FAILED", createdAt, pgTranId?, responseMsg?, cardToken?, traceId? }`. `players`: `{ [playerId]: { skins: ["default"], cardToken?, traceId? } }`. Za hakaton je JSON fajl dovoljan, bez baze.
3. Rute:
   | Ruta | Šta radi |
   |---|---|
   | `GET /api/health` | `{ ok: true }` (igra proverava da li je backend živ) |
   | `GET /api/catalog` | spisak skinova i cena |
   | `POST /api/purchase` `{ playerId, skinId, email?, name? }` | proveri da skin postoji i da ga igrač nema; **cena iz kataloga, nikad od igre**; napravi porudžbinu PENDING; `createSession`; vrati `{ orderId, paymentUrl }` |
   | `ALL /api/payment/return` | Payten vraća browser ovde (verovatno POST forma; prihvati i GET). Parsiraj `express.urlencoded`, `express.json` i `req.query`. **Na početku sve loguj** da vidiš šta tačno stiže. Nađi porudžbinu po `merchantPaymentId`/`pgOrderId`. Ako je `responseCode === "00"` i iznos odgovara → PAID, dodaj skin igraču, sačuvaj `pgTranId`. Inače FAILED + `responseMsg`. Vrati jednostavan HTML: „Plaćanje uspešno, vrati se u igru“ / „Plaćanje nije uspelo: …“. |
   | `GET /api/purchase/:orderId` | `{ status, skinId, message }` (igra ovo proverava svake 2 s) |
   | `GET /api/entitlements/:playerId` | `{ skins: [...] }` |
4. Dodatna provera (ako stigneš u ovom bloku, inače u bloku 6): posle povratka pozovi `ACTION=QUERYTRANSACTION` za tu porudžbinu i proveri da je zaista odobrena. Parametre pogledaj u API doc-u. Polje `bankResponseExtras` nekad stiže kao JSON **string**: ako je string, uradi `JSON.parse`.
5. **Da li `localhost` radi kao RETURNURL?** Browser je na istom računaru, pa bi trebalo. Ako Payten odbije `localhost` (ili traži https): pokreni tunel `cloudflared tunnel --url http://localhost:3000` (ili `ngrok http 3000`) i stavi dobijeni https URL u `PUBLIC_BASE_URL`. **Testiraj ovo u ovom bloku**, ne na prezentaciji.
6. Test bez igre: `curl -X POST localhost:3000/api/purchase -H "content-type: application/json" -d '{"playerId":"test1","skinId":"gold"}'` → otvori `paymentUrl` → plati → `curl localhost:3000/api/entitlements/test1` mora sadržati `gold`.

**Gotovo kad:** ceo krug iz curl-a + browser radi i skin se pojavi u entitlements.

### Blok 3 (h8–12): Godot strana: SaveData, Skins, ShopService, prodavnica
1. **`save_data.gd`**: `user://save.json` sa `{ player_id, owned_skins: ["default"], selected_skin: "default", language: "sr" }`. Pri prvom pokretanju `player_id` = `Crypto.new().generate_random_bytes(16).hex_encode()`. Funkcije `load()`, `save()`, `has_skin(id)`, `add_skins(arr)`.
2. **`skins.gd`** (ugovor 7.3):
   - Registar: `{ "default": { frames: "res://assets/hero/default/hero.tres", palette: null }, "gold": { frames: default, palette: {...} }, ... }`.
   - `get_hero_frames()`, `get_hero_material()` (za skin-paletu vrati `ShaderMaterial` sa `shaders/palette_swap.gdshader`), `set_skin(id)` (samo ako je kupljen ili besplatan) → `SaveData.save()` → `EventBus.skin_changed.emit(id)`.
   - Dok nema grafike, `hero.tres` ima sivi kvadrat u svih 6 animacija (`idle`, `walk`, `climb`, `push`, `hold`, `win`).
   - `palette_swap.gdshader`: najjednostavnije, pomeranje nijanse (hue shift) + nijansa boje; uniformi `hue_shift`, `tint`. Dva skina = nula dodatnog crtanja.
3. **`shop_service.gd`**:
   ```gdscript
   const BACKEND_URL := "http://localhost:3000"   # ili čitaj iz res://config.cfg
   func _call(method: int, path: String, body: Dictionary = {}) -> Dictionary:
   	var http := HTTPRequest.new()
   	add_child(http)
   	http.timeout = 10.0
   	var data := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
   	var err := http.request(BACKEND_URL + path, ["Content-Type: application/json"], method, data)
   	if err != OK:
   		http.queue_free(); return { "ok": false, "error": "offline" }
   	var r: Array = await http.request_completed   # [result, code, headers, body]
   	http.queue_free()
   	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] >= 400:
   		return { "ok": false, "error": "http_%d" % r[1] }
   	return { "ok": true, "data": JSON.parse_string(r[3].get_string_from_utf8()) }
   ```
   - `is_online()` → `GET /api/health`.
   - `fetch_catalog()`, `refresh_entitlements()` (server je izvor istine; rezultat upiši u `SaveData`).
   - `buy(skin_id)`: `POST /api/purchase` → `OS.shell_open(paymentUrl)` → emit `purchase_state_changed(id, "waiting")` → `Timer` na 2 s poziva `GET /api/purchase/:id` → na `PAID`: `refresh_entitlements()`, emit `"paid"`; na `FAILED`: emit `"failed"`; posle 5 min: `"failed"` (timeout). `cancel()` zaustavlja proveru, emit `"cancelled"`.
4. **Ekran prodavnice** (`scenes/ui/shop.tscn`): kartice skinova (pregled junaka u tom skinu, ime, cena u RSD, dugme Kupi / Izaberi / Izabran). Preko svega, prozor „Završi plaćanje u browseru…“ sa dugmetom Otkaži. Uspeh: kratka animacija + automatski izaberi novi skin. Neuspeh: poruka iz `responseMsg`. Offline: „Prodavnica trenutno nije dostupna“, a igra radi normalno.
5. Polje za email/ime pre prve kupovine (Payten traži `CUSTOMEREMAIL`, `CUSTOMERNAME`). Za demo može da bude unapred popunjeno.

**★ Sync 1 (h12):** kupovina radi iz igre: klik Kupi → browser → test kartica → igra sama otključa skin. Merge u `main`.

### Blok 4 (h12–18): Tok igre, meniji, HUD, zvuk
1. **`main.tscn`** (koren igre):
   ```
   Main (main_flow.gd)
     Level            (instanca A-ove scenes/level/level.tscn, PROCESS_MODE_PAUSABLE)
     HUD (CanvasLayer)
     Overlays (CanvasLayer, PROCESS_MODE_ALWAYS): Title, Intro, Pause, Shop, WallMessage, Ending, Credits, Transition
     FX (CanvasLayer): glitch ColorRect preko celog ekrana
   ```
   `main_flow.gd` je jednostavna mašina stanja: `TITLE → INTRO → ROOM(1..3) → ENDING_CHOICE → ENDING_STAY | ENDING_RESTORE → CREDITS → TITLE`.
2. **Naslovni ekran:** logo, Igraj, Prodavnica, Izlaz. Pozadina može da bude soba 1 iza (`level.load_room("room1")` sa isključenim unosom).
3. **Pauza (Esc):** `get_tree().paused = true`, emit `game_paused`. Nastavi / Restart sobe (`level.restart_room()`) / Prodavnica / Naslovni ekran.
4. **HUD:** broj dijamanata (`diamond_collected`, `get_diamonds()` posle `room_loaded`), broj sobe, mali podsetnik „Z undo · R restart“.
5. **Prelaz između soba:** na `room_completed` → isključi unos, tranzicija (ekran klizne/potamni 0.5 s preko `Transition` overlay-a), `level.load_room(sledeća)`, promena muzike. Posle sobe 3 nema `room_completed`; kraj počinje na `final_diamond_touched`.
6. **`audio.gd`:** `play_music(track, fade := 1.0)` (dva `AudioStreamPlayer`-a za glatki prelaz), `play_sfx(name)` (mali pool). Mapiranje signala na zvuke: `hero_moved`→korak, `dirt_cut`→sečenje, `boulder_pushed`→guranje, `object_landed`→doskok, `diamond_collected`→dijamant, `rotation_warning`→upozorenje, `rotation_started`→okretanje, `hero_died`→glitch, `ice_broken`→led, kucanje teksta, klik u meniju, raspadanje. Muzika: `room_loaded` → tema sobe (džungla / led / memorija), kraj → posebne obrade.
7. **`texts.gd`** + `data/texts.json` `{ "sr": {...}, "en": {...} }`, `Texts.t(key)`. Svi tekstovi iz dizajn dokumenta idu ovde (uvod, poruke `r1_msg_*`, kraj). Jezik bira `SaveData.language`.

**★ Sync 2 (h18): test zabave.** Posle ovoga zaključaj odluke o skinovima, cenama i modelu plaćanja (faza 6).

### Blok 5 (h18–26): Priča
1. **Uvod** (`scenes/story/intro.tscn`): crn ekran, tekst se kuca slovo po slovo (zvuk po slovu), pikselast font, linije: „Učitavanje sačuvane igre… (2006)“ / „Greška: datoteka oštećena.“ / „Pokreće se nova verzija.“ Posle → pritisni taster → soba 1. Pre uvoda moderan naslovni ekran (kontrast staro/novo).
2. **Poruke na zidovima:** na `message_nearby(id)` pokaži panel „urezano u kamen“ na dnu ekrana sa `Texts.t(id)`; na `message_left` sakrij. (Panel na dnu umesto teksta na zidu, jer bi se tekst na zidu okretao sa sobom.)
3. **Pikselasti original koji prati** (`scripts/story/follower.gd`):
   - Pojavljuje se na `ice_broken(origin)` u sobi 2, na ćeliji `origin` (ili centru bloka 2×2). Kratak bljesak i komadi leda.
   - Dodaj ga kao dete `level.get_room_container()` (tako se pomera sa sobom); u `_process` drži `global_rotation = 0` da ostane uspravan i tokom okretanja.
   - Prati: na `hero_moved(from, to)` → tween na ćeliju `from` za 0.2 s (= `STEP_TICKS * TICK`). Nije deo simulacije, kamenje prolazi kroz njega.
   - Na `rotation_finished(cw)`: `cell = GridMath.rotate_cell(cell, cw)`, postavi poziciju bez tween-a.
   - Na `undo_performed`/`rewound`/`room_restarted`: stavi ga na `hero_cell` i uradi kratak fade-in (najjednostavnije, ne mora savršeno).
   - Na `room_loaded("room3")`: napravi ga ponovo pored junaka (`get_hero_cell()`). U sobi 2, posle `undo_performed`/`rewound`/`room_restarted`: ako `level.is_ice_intact()` → ukloni ga (led je vraćen, original je opet zaleđen).
   - Izgled: `shaders/damaged_original.gdshader`, uniform `damage` 0..1 (sivo + 50 % providno + povremeno treperenje). U sobi 2: `damage = 1`. U sobi 3 na svaki `diamond_collected`: `damage = 1 - collected/total` (vraća boju).
4. **Junak treperi u sobi 3:** `level.get_hero_node()`: povremeno (svakih 2–4 s) `modulate.a` treperi 0.1 s, uz blagi glitch.
5. **Kraj** (`scenes/ui/ending.tscn`): na `final_diamond_touched` → `level.set_input_enabled(false)` → sistemska poruka se kuca: „Samo jedna verzija može da postoji.“ → dva dugmeta OSTANI / VRATI GA (strelice + Enter).
   - **OSTANI:** original postaje plav (tint) i bledi (ponovno zaleđivanje); `level.play_hero_animation("win")`; tekst „Nova verzija je pokrenuta. Stara je obrisana.“; hladna muzika → špica.
   - **VRATI GA:** junak se raspadne u kvadratiće koji odlete u originala (shader ili `CPUParticles2D`); slika hrama u staroj pikselastoj grafici sa malim junakom; chiptune verzija teme; „Neke stvari ne treba zameniti. Samo ih se treba setiti.“ → špica.
6. **Špica:** imena tima, klizi naviše, Enter → naslovni ekran.

**★ Sync 3 (h26):** cela igra od naslova do špice.

### Blok 6 (h26–36): Efekti, grafika, plaćanje do kraja
1. **Efekti (svi iz koda, dizajn ih ne crta):**
   - Glitch na `hero_died`: shader preko celog ekrana (`hint_screen_texture`): trake se pomeraju, RGB razdvajanje, šum, 0.6 s (`Consts.DEATH_FX_TIME`).
   - Čestice: `dirt_cut` → list/sneg/prah po temi sobe; `object_landed` → prašina; `ice_broken` → komadi leda + bljesak. Pozicija: `level.cell_to_global(cell)`.
   - Sakupljen dijamant: kopija sprite-a leti od `cell_to_global` do ikone u HUD-u i smanjuje se.
   - Sjaj bloka na `rotation_warning`: svetla pulsirajuća kopija na `cell_to_global(cell)` 0.5 s.
2. Ubaci UI grafiku, fontove (jedan moderan, jedan pikselast), zvukove i muziku od dizajnera.
3. **Plaćanje: slučajevi grešaka** (testiraj svaki):
   - [ ] Backend ugašen → prodavnica kaže „nije dostupna“, igra radi.
   - [ ] Igrač zatvori browser → Otkaži u igri radi; porudžbina ostaje PENDING na serveru (to je ok).
   - [ ] Odbijena kartica / pogrešan CVV → igra pokaže poruku, skin nije otključan.
   - [ ] Isti skin se ne može kupiti dva puta (server odbija).
   - [ ] Posle restarta igre kupljeni skin je i dalje tu (`refresh_entitlements` pri pokretanju).
4. Faza 6 (bonus, sekcija 3 ovog plana), samo ako je tim izabrao i osnovna kupovina radi bez greške.

**★ Sync 4 (h36): FEATURE FREEZE.**

### Blok 7 (h36–48): Poliranje i demo
- Napiši **demo skriptu za plaćanje** (šta se klikće, koja kartica, šta se pokazuje na portalu) i prođi je **3 puta** pre prezentacije.
- Pre prezentacije: backend pokrenut, `.env` na mestu, internet radi, podrazumevani browser otvara link, tunel (ako se koristi) živ.
- **Snimi rezervni video** celog toka kupovine, ako internet na prezentaciji zakaže.
- h44: finalni Windows export zajedno sa A.

---

## 3. Faza 6: bonus plaćanje (ČEKA ODLUKU TIMA, vidi otvorena pitanja)

PDF je posvećen **CIT/MIT** transakcijama. Ako žiri gleda da li smo ih iskoristili, ovo je jak poen. Opcije, od najbolje za demo:

### 6a. „Brza kupovina“ sačuvanom karticom (CIT + MIT „U“), preporuka
1. Prva kupovina, uz čekiran „Zapamti karticu“ u igri: `SESSIONTOKEN` sa
   `EXTRA = {"saveCard":"YES","SALE":"YES","RecurringType":"Subscription","Recurring":"C"}` (PDF str. 6). HPP strana nudi čekboks za čuvanje kartice. (`ForceSave` čuva bez čekboksa, ali korisnik mora biti obavešten, zato ga ne koristimo.)
2. Iz odgovora na povratku sačuvaj kod igrača `cardToken` i `TRACEID` iz `bankResponseExtras` (PDF str. 7).
3. Sledeće kupovine: `POST /api/purchase/quick { playerId, skinId }` → backend direktno zove `ACTION=SALE` sa `CARDTOKEN`, `CUSTOMER` = **isti** `playerId` kao u prvoj kupovini, `MERCHANTPAYMENTID`, `AMOUNT`, `CURRENCY=RSD`, `EXTRA = {"Recurring":"U","RecurringType":"Subscription","TraceID":"<sačuvan TRACEID>"}` (PDF str. 8 i 10). Bez browsera, odgovor stiže odmah; `responseCode "00"` → otključaj.
   Napomena: primer koda u PDF-u za MIT SALE posle odgovora radi redirect na HPP, što deluje kao kopirana greška. MIT SALE je server–server, čitaj `responseCode` direktno iz odgovora.
4. U igri: dugme „Kupi jednim klikom (•••• 8652)“ sa potvrdom („Naplatiće se 199 RSD sa sačuvane kartice. Potvrdi?“).

### 6b. „Retro Pass“ pretplata (MIT „R“ preko RECURRINGPLANADD)
Mesečna pretplata (npr. 99 RSD) otključava sve skinove. Prvo CIT kao u 6a, pa `ACTION=RECURRINGPLANADD` sa `RECURRINGPLANCODE`, `RECURRINGAMOUNT`, `RECURRENCECOUNT`, `FREQUENCY`, `OCCURRENCE: "MONTH"`, `STARTDATE` u budućnosti, `CARDTOKEN` i `EXTRA = {"Recurring":"R","RecurringType":"Subscription","TraceID":"..."}` (PDF str. 8–9). Teže za pokazati uživo (naplata je u budućnosti); pokazuje se plan na portalu.

**Preporuka:** osnovna kupovina (obavezno) + 6a ako ostane vremena do h36. 6b samo ako je tim baš za to.

---

## 4. Kontrolna lista pre sync-a 4
- [ ] Lozinka trgovca nije nigde u git-u ni u Godot projektu (`git grep` po delu lozinke).
- [ ] Cena dolazi samo iz `catalog.js`.
- [ ] `MERCHANTPAYMENTID` je jedinstven i ≤ 20 znakova.
- [ ] Ceo tok: naslov → uvod → soba 1 → 2 → 3 → izbor → oba kraja → špica → naslov.
- [ ] Pauza zaustavlja igru; prodavnica radi iz pauze; posle kupovine novi skin se vidi odmah u sobi (`skin_changed`).
- [ ] Original prati junaka, ostaje uspravan pri okretanju, ispravan posle undo.
- [ ] Glitch se pušta na svaku smrt i traje koliko A čeka (0.6 s).
- [ ] Poruke na zidovima se pojavljuju i nestaju pravilno i posle okretanja sobe.
- [ ] Svi tekstovi su iz `texts.json` (nema teksta upisanog direktno u scenama).

## 5. Ako kasniš (seci ovim redom)
1. Faza 6 (bonus plaćanje)
2. Junak treperi u sobi 3
3. Raspadanje u piksele → obično bledenje
4. Original koji prati → pojavljuje se samo na kraju
5. Muzika po sobi → jedna tema za celu igru
6. Pregled skina u prodavnici → samo ime i boja

**Nikad ne seci:** jednu potpunu kupovinu skina preko Payten-a, uvodni tekst, kraj sa izborom, prelaz između soba.
