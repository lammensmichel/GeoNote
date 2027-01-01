-- Contenu de depart du compte officiel GeoNote (tickets #18 et #79).
-- FICHIER GENERE, ne pas modifier a la main. Commande et regles :
-- docs/migrations.md, section « Contenu de depart par migration ».
-- Une fois fusionnee, cette migration ne change plus : une correction du
-- contenu passe par seedcontent (docs/contenu-depart.md).
--
-- Additive : seulement des INSERT. Relancer cette migration, ou lancer
-- ensuite seedcontent -apply, n'ajoute rien (meme regle de doublon).
-- Messages publics qui n'expirent pas ; mysteres : rayon 50 m et accroche.
-- Fichiers lus : gent.csv (43) leuven.csv (44) ; total 87 message(s).

-- Compte officiel : cree seulement si aucun compte n'a le role 'official'.
-- Pas de mot de passe (connexion refusee), adresse en .invalid (aucun
-- courrier possible). Nom ou adresse deja pris : rien n'est cree, et les
-- messages ci-dessous ne sont pas inseres non plus.
INSERT INTO users (username, email, password_hash, role)
SELECT 'GeoNote', 'officiel@geonote.invalid', '', 'official'
WHERE NOT EXISTS (SELECT 1 FROM users WHERE role = 'official')
ON CONFLICT DO NOTHING;

-- gent.csv
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op 16 november 1949 bezetten 138 Gentse studenten het Gravensteen uit protest tegen een nieuwe biertaks. Ze lieten het valhek zakken, sloten een wachter op in een kast en bekogelden de politie met rot fruit. Niemand werd vervolgd.'::text, ST_SetSRID(ST_MakePoint(3.72056, 51.05722), 4326), ARRAY['gent', 'ugent', 'gravensteen']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Sinds 1995 laat de stad graffitikunstenaars hier legaal de muren bespuiten: het Werregarenstraatje is een gedoogzone. Enige regel: respecteer werk dat beter is dan het jouwe, en gun de buren ''s avonds hun rust. Kom later terug: het kunstwerk verandert constant.'::text, ST_SetSRID(ST_MakePoint(3.72463, 51.05549), 4326), ARRAY['gent', 'graffiti', 'streetart']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ghent''s "fourth tower": the Boekentoren by Henry van de Velde, 64 m tall, built 1936-1942. It holds over three million items on about 46 km of shelves. During WWII the German army took it over for the view. Exam stress? You''re studying next to a monument.'::text, ST_SetSRID(ST_MakePoint(3.72583, 51.04472), 4326), ARRAY['gent', 'ugent', 'boekentoren']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Sint-Pietersplein is met 80 op 200 meter het grootste open plein van Gent. Hier vinden elk jaar de Student Kick-Off en de Halfvastenfoor plaats.'::text, ST_SetSRID(ST_MakePoint(3.72639, 51.04278), 4326), ARRAY['gent', 'studentkickoff', 'sintpietersplein']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op 26 januari 1340 werd hier de Engelse koning Edward III uitgeroepen tot koning van Frankrijk, aan het begin van de Honderdjarige Oorlog. De man die dat deed, werd in 1345 vermoord. Wie? Het standbeeld in het midden verklapt het. En de Vrijdagmarkt zelf? Die bestaat al sinds 1199.'::text, ST_SetSRID(ST_MakePoint(3.72578, 51.05645), 4326), ARRAY['gent', 'vrijdagmarkt', 'geschiedenis']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Belfort is 91 meter hoog, het hoogste van België. Bouw gestart in 1313, klaar in 1380. Sinds 1999 staat het samen met andere Belgische belforten op de UNESCO-werelderfgoedlijst; in 2005 kwamen er Franse bij.'::text, ST_SetSRID(ST_MakePoint(3.72528, 51.05389), 4326), ARRAY['gent', 'belfort', 'unesco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op 11 april 1934 werd het paneel De Rechtvaardige Rechters uit het Lam Gods gestolen. Er volgden 13 losgeldbrieven. Arsène Goedertier zei op zijn sterfbed dat hij als enige wist waar het paneel lag. Het is tot vandaag niet teruggevonden.'::text, ST_SetSRID(ST_MakePoint(3.72694, 51.05306), 4326), ARRAY['gent', 'lamgods', 'sintbaafs']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Sint-Niklaaskerk is een van de mooiste voorbeelden van Scheldegotiek. Haar toren diende als uitkijkpost en droeg de stadsklokken, nog vóór er een Belfort was. Het Cavaillé-Coll-orgel uit 1856 zat decennia in een houten kist en kwam pas in 2010 weer tevoorschijn.'::text, ST_SetSRID(ST_MakePoint(3.7229, 51.05397), 4326), ARRAY['gent', 'sintniklaaskerk']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ghent City Hall has a Pacification Hall, named after the Pacification of Ghent, proclaimed in 1576. The building took centuries: construction started in 1321 and it was only completed in 1881.'::text, ST_SetSRID(ST_MakePoint(3.7253, 51.0545), 4326), ARRAY['gent', 'cityhall', 'history']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Sint-Michielsbrug werd gebouwd tussen 1905 en 1909, ontworpen door Louis Cloquet. Op deze plek lag eerder een draaibrug, en een overgang wordt al in 1322 vermeld. Vanaf deze brug zie je de drie Gentse torens samen: Sint-Niklaas, Belfort en Sint-Baafs.'::text, ST_SetSRID(ST_MakePoint(3.72055, 51.05383), 4326), ARRAY['gent', 'sintmichielsbrug', 'view']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Graslei was deel van de middeleeuwse haven en geldt als een van de oudste plekken van Gent. De monumentale gevels werden gerestaureerd voor de Wereldtentoonstelling van 1913 in Gent. Perfecte spot voor een avond aan het water.'::text, ST_SetSRID(ST_MakePoint(3.72085, 51.05526), 4326), ARRAY['gent', 'graslei', 'leie']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Geeraard de Duivelsteen is genoemd naar ridder Geeraard Vilain (1210-1270), die zijn bijnaam "de Duivel" kreeg door zijn donkere huid en haar. Het gebouw was al wapenarsenaal, klooster, school, krankzinnigengesticht, gevangenis, brandweerkazerne en rijksarchief.'::text, ST_SetSRID(ST_MakePoint(3.72844, 51.0521), 4326), ARRAY['gent', 'erfgoed']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Hier stond het Prinsenhof, waar keizer Karel in 1500 werd geboren. Het paleis telde zo''n 300 kamers en had zelfs een dierentuin met leeuwen. In 1776 werd het verkocht en grotendeels afgebroken. Wat overblijft: de Donkere Poort, op de Bachtenwalle.'::text, ST_SetSRID(ST_MakePoint(3.71583, 51.05917), 4326), ARRAY['gent', 'keizerkarel', 'prinsenhof']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Gent begon hier: in de 7e eeuw stichtte Sint-Amandus de abdij Ganda, Keltisch voor "riviermonding", aan de samenvloeiing van Schelde en Leie. In 1340 werd Jan van Gent hier geboren. Keizer Karel liet de abdij in 1540 afbreken voor een dwangburcht.'::text, ST_SetSRID(ST_MakePoint(3.73628, 51.05384), 4326), ARRAY['gent', 'sintbaafsabdij', 'geschiedenis']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Portus Ganda, de jachthaven aan de Veerkaai, opende in 2005 als aanlegplaats voor wie de Vlaamse waterwegen per boot verkent. Ganda was de oude naam van de abdij vlakbij, Keltisch voor "riviermonding". Wandel even door naar de ruïnes van de Sint-Baafsabdij.'::text, ST_SetSRID(ST_MakePoint(3.73389, 51.05444), 4326), ARRAY['gent', 'portusganda', 'water']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Rabot werd van 1489 tot 1491 gebouwd op de plek waar de Lieve de stadsgracht kruist. Met deze versterkte sluis kon de stad het land rond Gent onder water zetten.'::text, ST_SetSRID(ST_MakePoint(3.71314, 51.06041), 4326), ARRAY['gent', 'rabot', 'erfgoed']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Meet Dulle Griet, a medieval wrought-iron bombard with a 64 cm calibre. Ghent used it in the 1452 siege of Oudenaarde, lost it during the retreat, and only got it back in 1578. Its sister gun is Mons Meg, today at Edinburgh Castle.'::text, ST_SetSRID(ST_MakePoint(3.72407, 51.05729), 4326), ARRAY['gent', 'dullegriet', 'history']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Blandijn, het gebouw van de Faculteit Letteren & Wijsbegeerte, werd in 1960 voor een eerste deel in gebruik genomen. In de jaren 60 tot 80 was de Blandijn het toneel van verschillende studentenbetogingen, met als hevigste die van 1969. Activisme zit hier in de muren.'::text, ST_SetSRID(ST_MakePoint(3.72528, 51.04426), 4326), ARRAY['gent', 'ugent', 'blandijn']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Aula, ontworpen door Louis Roelandt, werd op 3 oktober 1826 plechtig ingehuldigd. Sinds 1988 zijn de zuilen het logo van de UGent. En in 2000 wikkelde Jan Fabre die zuilen in 600 kilo ham voor een tentoonstelling. Ja, echt.'::text, ST_SetSRID(ST_MakePoint(3.72349, 51.05212), 4326), ARRAY['gent', 'ugent', 'aula']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Al sinds 1772 is er elke zondagochtend bloemenmarkt op de Kouter. Volgens de stadslegende kwam hovenier Toontje Verstuyft hier op de eerste zondag van juni met madeliefjes. Na een zware zaterdag: de ideale ontnuchtering.'::text, ST_SetSRID(ST_MakePoint(3.72322, 51.0501), 4326), ARRAY['gent', 'kouter', 'bloemenmarkt']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Citadelpark ligt waar tussen 1819 en 1831 een Hollandse citadel werd gebouwd, een van de grootste van Europa. Het park kwam er in 1875, de citadel verdween voor de Wereldtentoonstelling van 1913. Vandaag staan hier zo''n 1.300 bomen.'::text, ST_SetSRID(ST_MakePoint(3.7194, 51.03687), 4326), ARRAY['gent', 'citadelpark', 'groen']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('''t Kuipke is een wielerpiste van amper 166,67 meter met steile bochten, vandaar de bijnaam. Het gebouw was eerst een serre, werd in 1927 als velodroom geopend en werd na een brand in 1962 heropgebouwd. Op 21 maart 1959 speelde Louis Armstrong hier.'::text, ST_SetSRID(ST_MakePoint(3.72083, 51.03861), 4326), ARRAY['gent', 'kuipke', 'koers']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Watersportbaan is 2.300 meter lang en 76 meter breed, met vijf banen. Ze werd aangelegd voor het EK roeien van 1955 en is sinds 1954 in gebruik. Rondom ligt een Finse piste van 5.000 meter: populair bij joggers uit de buurt.'::text, ST_SetSRID(ST_MakePoint(3.69194, 51.04917), 4326), ARRAY['gent', 'blaarmeersen', 'sport']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Plantentuin van de UGent opende op 19 juli 1797, toen nog bij de Baudelo-abdij. In 1903 verhuisde hij hierheen, aan de rand van het Citadelpark. Vandaag vind je er meer dan 10.000 soorten en verschillende serres.'::text, ST_SetSRID(ST_MakePoint(3.72271, 51.0354), 4326), ARRAY['gent', 'ugent', 'plantentuin']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ghent''s main library De Krook opened on 10 March 2017, designed by RCR Arquitectes with Coussée & Goris (chosen from 99 entries). The name comes from the bend (krook) of the Scheldt around the site. UGent research groups work on the 4th floor.'::text, ST_SetSRID(ST_MakePoint(3.72861, 51.04889), 4326), ARRAY['gent', 'dekrook', 'library']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Stadshal werd in 2012 voltooid, ontworpen door Robbrecht & Daem met Marie-José Van Hee. Een dak van hout en staal op betonnen pijlers, dat zo''n 40 meter overspant. Het ontwerp zorgde eerst voor veel discussie voordat het bewonderd werd.'::text, ST_SetSRID(ST_MakePoint(3.72438, 51.05401), 4326), ARRAY['gent', 'stadshal', 'architectuur']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Pand is een voormalig dominicanenklooster. In de 16e eeuw kwam hier de eerste theologische universiteit van Gent. In de 19e eeuw werd het verhuurd aan studenten, kunstenaars en armen en kreeg het de bijnaam "vlooienpaleis". Vandaag huist hier de UGent.'::text, ST_SetSRID(ST_MakePoint(3.72024, 51.05286), 4326), ARRAY['gent', 'ugent', 'hetpand']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: kijk helemaal naar de top van het Belfort. Welk dier waakt daar over de stad? Antwoord: een vergulde draak. Al sinds de 14de eeuw staat er een draak op het Belfort.'::text, ST_SetSRID(ST_MakePoint(3.72528, 51.05393), 4326), ARRAY['gent', 'belfort', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Wie waakt er boven op het Belfort over Gent?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: bekijk het reliëf boven de deur van het kleine barokke gebouwtje tegen het Belfort. Wat zie je? Antwoord: een dochter die haar gevangen vader de borst geeft (Romeinse caritas). Daarom heet dit de Mammelokker. Het was van 1742 tot 1902 de ingang van de stadsgevangenis.'::text, ST_SetSRID(ST_MakePoint(3.72494, 51.05379), 4326), ARRAY['gent', 'mammelokker', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Het gekste beeldhouwwerk van de binnenstad hangt boven een gevangenisdeur…'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: zoek op de brug de bronzen figuur die een draak verslaat. Wie is het? Antwoord: aartsengel Michaël, die volgens het Bijbelverhaal de draak uit de hemel verdreef.'::text, ST_SetSRID(ST_MakePoint(3.72055, 51.05387), 4326), ARRAY['gent', 'sintmichielsbrug', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Op deze brug vecht iemand al meer dan een eeuw met een draak.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: bekijk de twee gevels van het stadhuis. Waarom lijken ze op twee verschillende gebouwen? Antwoord: de kant aan de Hoogpoort is laatgotisch (1519-1539), de kant aan de Botermarkt renaissance (1595-1618). Een eeuw bouwen, twee stijlen.'::text, ST_SetSRID(ST_MakePoint(3.7253, 51.05454), 4326), ARRAY['gent', 'stadhuis', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Eén stadhuis, twee gezichten. Zie jij het?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: zoek huisnummer 11 op de Graslei. Wat was dit gebouwtje vroeger? Antwoord: het Tolhuisje. De Graslei was deel van de middeleeuwse haven van Gent.'::text, ST_SetSRID(ST_MakePoint(3.72102, 51.05472), 4326), ARRAY['gent', 'graslei', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Eén huisje aan de Graslei liet elke schipper betalen…'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: bekijk de poort voor je. Hoeveel torens flankeren de gewelfde doorgang? Antwoord: twee. Dit is de Donkere Poort, het enige wat overblijft van het Prinsenhof waar keizer Karel in 1500 werd geboren.'::text, ST_SetSRID(ST_MakePoint(3.71519, 51.0594), 4326), ARRAY['gent', 'keizerkarel', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Van een paleis met 300 kamers bleef maar één ding over.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: kun je nog in de loop van Dulle Griet kijken? Antwoord: nee, de loop werd definitief dichtgemaakt. Vroeger werd het kanon vaak als vuilbak gebruikt, en dronkaards sliepen er soms in.'::text, ST_SetSRID(ST_MakePoint(3.72407, 51.05733), 4326), ARRAY['gent', 'dullegriet', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Dit kanon had ooit nachtelijke gasten.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: kijk naar de vloer aan de hoofdingang van de kerk. Welk symbool zit in een tegel verwerkt? Antwoord: een sint-jakobsschelp, het teken van de apostel Jakobus en van de pelgrims naar Santiago de Compostela.'::text, ST_SetSRID(ST_MakePoint(3.72785, 51.05655), 4326), ARRAY['gent', 'sintjacobs', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Wie hier binnenloopt, stapt over een pelgrimsteken.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: wie staat er in brons in het midden van het plein, en wie maakte het beeld? Antwoord: Jacob van Artevelde, door de Gentse beeldhouwer Pierre De Vigne-Quyo, onthuld in 1863. Hij werd in 1345 vermoord.'::text, ST_SetSRID(ST_MakePoint(3.72553, 51.05693), 4326), ARRAY['gent', 'vrijdagmarkt', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Hij riep hier in 1340 een Engelse koning uit tot koning van Frankrijk.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: welke kleur heeft de steen van deze kerk, en waar komt hij vandaan? Antwoord: blauwgrijze steen uit de streek van Doornik. Typisch voor de Scheldegotiek.'::text, ST_SetSRID(ST_MakePoint(3.7229, 51.05401), 4326), ARRAY['gent', 'sintniklaaskerk', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'De stenen van deze kerk kwamen van ver buiten Gent…'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: tel de torens van het Rabot. Hoeveel? Antwoord: twee.'::text, ST_SetSRID(ST_MakePoint(3.71314, 51.06045), 4326), ARRAY['gent', 'rabot', 'mystery']::text[], 'mystery'::text, NULL::timestamptz, 'Een sluis die eruitziet als een kasteel. Tel mee.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het is zover: de Gentse Feesten 2027 starten vandaag, vrijdag 16 juli, en lopen tot en met zondag 25 juli. Tien dagen muziek, theater en straatanimatie op tientallen pleinen in de binnenstad. Tot op de pleinen!'::text, ST_SetSRID(ST_MakePoint(3.72528, 51.05397), 4326), ARRAY['gent', 'gentsefeesten']::text[], 'capsule'::text, '2027-07-16T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Halfvastenfoor is terug op het Sint-Pietersplein, van 27 februari tot en met 21 maart 2027, met meer dan 80 attracties. 600 jaar geleden was dit geen kermis maar een internationale jaarbeurs. Neem de tram naar het Sint-Pietersplein.'::text, ST_SetSRID(ST_MakePoint(3.72639, 51.04282), 4326), ARRAY['gent', 'halfvastenfoor']::text[], 'capsule'::text, '2027-02-27T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Vandaag, zaterdag 27 februari 2027, vertrekt de Omloop Het Nieuwsblad in Gent: de start van het openingsweekend. Gent is startstad van 2026 tot en met 2031.'::text, ST_SetSRID(ST_MakePoint(3.72083, 51.03865), 4326), ARRAY['gent', 'omloop', 'koers']::text[], 'capsule'::text, '2027-02-27T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Eerste zondag van juni 2027: 255 jaar geleden, in 1772, begon volgens de stadslegende Toontje Verstuyft hier bloemen te verkopen. De zondagse bloemenmarkt op de Kouter is nog altijd springlevend. Breng iemand een bloemetje mee.'::text, ST_SetSRID(ST_MakePoint(3.72322, 51.05014), 4326), ARRAY['gent', 'kouter', 'bloemenmarkt']::text[], 'capsule'::text, '2027-06-06T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op 9 oktober 1817 opende de Rijksuniversiteit Gent, de huidige UGent. Vandaag blaast ze 210 kaarsjes uit. Bouwheer van deze Aula was koning Willem I, wat je nog leest in de Latijnse inscriptie op de fries.'::text, ST_SetSRID(ST_MakePoint(3.72349, 51.05216), 4326), ARRAY['gent', 'ugent', 'verjaardag']::text[], 'capsule'::text, '2027-10-09T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));

-- leuven.csv
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Dit stadhuis is Brabantse laatgotiek, gebouwd tussen 1439 en 1469. Er waren drie bouwmeesters nodig: Sulpitius van Vorst, Jan Keldermans II en Matheus de Layens, die het in 1469 afwerkte.'::text, ST_SetSRID(ST_MakePoint(4.70111, 50.87889), 4326), ARRAY['leuven', 'stadhuis']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('236 beelden op deze gevel, en geen enkel is middeleeuws: ze kwamen er pas na 1850. De nissen en consoles zijn wel origineel. Op de eerste verdieping figuren uit de Leuvense geschiedenis, op de tweede heiligen, helemaal bovenaan graven van Leuven en hertogen van Brabant.'::text, ST_SetSRID(ST_MakePoint(4.70111, 50.87893), 4326), ARRAY['leuven', 'stadhuis', 'erfgoed']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('In 2005 viel het bloementapijt op de Grote Markt door een administratieve fout samen met de start van de wielerwedstrijd Jef Scherens. Burgemeester Louis Tobback vond een compromis: de renners vertrokken aan de rand van de stad en het tapijt van dat jaar eerde de wielersport.'::text, ST_SetSRID(ST_MakePoint(4.70139, 50.87917), 4326), ARRAY['leuven', 'grotemarkt']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('In deze kerk hangt het Laatste Avondmaal van Dirk Bouts, geschilderd tussen 1464 en 1468, nog altijd op de plek waarvoor het gemaakt werd. Tussen twee lessen door een Vlaamse Primitief: waarom niet?'::text, ST_SetSRID(ST_MakePoint(4.70121, 50.87954), 4326), ARRAY['leuven', 'dirkbouts', 'kunst']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: kijk naar de toren. Is hij af? Antwoord: nee, hij is nooit afgewerkt. In 1505 ontwierp Joost Matsys drie torens; de middelste zou zo''n 170 m halen. In 1541 stopte men op minder dan een derde, en tussen 1570 en 1604 stortte een deel in. Een maquette van het plan staat in de zuidelijke dwarsbeuk.'::text, ST_SetSRID(ST_MakePoint(4.70121, 50.87958), 4326), ARRAY['leuven', 'sintpieter']::text[], 'mystery'::text, NULL::timestamptz, 'Aan deze toren ontbreekt iets. Iets heel groots.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Fiere Margriet was een dienstmeid die in 1225 door dieven werd vermoord langs de Dijle. Haar relieken liggen in een eigen kapel in deze kerk. In 1896 werd haar zaligverklaring opgestart en in 1905 bevestigde paus Pius X haar verering. Een middeleeuwse true crime, gewoon hier binnen.'::text, ST_SetSRID(ST_MakePoint(4.70121, 50.87962), 4326), ARRAY['leuven', 'fieremargriet']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ken je het logo van de KU Leuven? Het is gebaseerd op de Sedes Sapientiae, de Zetel der Wijsheid: Maria met Kind. Het beeld dat Nicolaas de Bruyne in 1442 maakte, staat hier in de Sint-Pieterskerk. Je studentenkaart heeft dus een middeleeuwse voorouder.'::text, ST_SetSRID(ST_MakePoint(4.70121, 50.87966), 4326), ARRAY['kuleuven', 'sedessapientiae']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: wat stroomt er in het hoofd van deze student, en wat houdt hij in zijn andere hand? Antwoord: water, en een open boek. Zijn echte naam is Fons Sapientiae, bron der wijsheid. Studenten verkleden hem geregeld, en volgens Visit Leuven belandt er soms afwasmiddel in de fontein.'::text, ST_SetSRID(ST_MakePoint(4.70184, 50.87923), 4326), ARRAY['leuven', 'fonske']::text[], 'mystery'::text, NULL::timestamptz, 'Hier staat een student die op een heel eigen manier studeert.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Meet Fonske, officially Fons Sapientiae, the Fountain of Wisdom. Sculptor Jef Claerhout made him in 1975 for the university''s 550th birthday. The square he stands on was Maarschalk Fochplein until 2011; it now honours Pieter De Somer, first rector of the Dutch-speaking university.'::text, ST_SetSRID(ST_MakePoint(4.70184, 50.87927), 4326), ARRAY['leuven', 'fonske', 'studentlife']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Oude Markt kreeg marktrecht in 1150. Vandaag staat hij bekend als de langste toog van de wereld, maar kijk ook eens naar de zuidkant: daar staat de gevel van het Drievuldigheidscollege, en in juli zijn er elke vrijdag Beleuvenissen-concerten.'::text, ST_SetSRID(ST_MakePoint(4.69944, 50.87806), 4326), ARRAY['leuven', 'oudemarkt']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: waar zit de kotmadam op, en is er nog plaats? Antwoord: op een bank, en ja, naast haar mag je gaan zitten. Het beeld werd onthuld op 16 mei 1985. Meter was de toen oudste kotmadam van Leuven.'::text, ST_SetSRID(ST_MakePoint(4.6997, 50.87846), 4326), ARRAY['leuven', 'kotmadam', 'kot']::text[], 'mystery'::text, NULL::timestamptz, 'Iemand wacht hier al sinds 1985 op haar kotstudenten.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: deze oude pomp op de Oude Markt, werkt die nog? Antwoord: ja, de Sint-Janspomp werkt nog. Op het plein staat nog een tweede oude pomp, de Collegepomp. Zoek ze allebei.'::text, ST_SetSRID(ST_MakePoint(4.69989, 50.87866), 4326), ARRAY['leuven', 'oudemarkt']::text[], 'mystery'::text, NULL::timestamptz, 'Op dit plein staan twee oude waterpompen. Eén ervan staat vlak bij jou.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: hoe oud schat je deze pomp? Antwoord: de Collegepomp is een overblijfsel uit 1724. Haar buur aan de andere kant van het plein, de Sint-Janspomp, werkt nog altijd. Twee pompen, één plein: heb je ze allebei gevonden?'::text, ST_SetSRID(ST_MakePoint(4.6988, 50.87742), 4326), ARRAY['leuven', 'oudemarkt', 'erfgoed']::text[], 'mystery'::text, NULL::timestamptz, 'Deze pomp heeft al meer studenten zien passeren dan eender wie.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Deze hal was een lakenhal: de bouw van de oudste delen begon op 11 april 1317. Vanaf 1431 trok de universiteit erin, eerst samen met de ambachten. Vandaag is het het hoofdgebouw van de KU Leuven, en in een van de zalen worden nog altijd publieke doctoraten verdedigd.'::text, ST_SetSRID(ST_MakePoint(4.70055, 50.8779), 4326), ARRAY['kuleuven', 'naamsestraat']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('In de nacht van 25 op 26 augustus 1914 staken Duitse troepen de bibliotheek in deze hal in brand. Onder meer 750 middeleeuwse handschriften gingen verloren; enkel de buitenmuren bleven staan. De herstelde hal werd ingehuldigd op 28 juni 1927. Vandaag is het 113 jaar geleden.'::text, ST_SetSRID(ST_MakePoint(4.70055, 50.87794), 4326), ARRAY['leuven', 'wo1', 'geschiedenis']::text[], 'capsule'::text, '2027-08-25T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Gelukkige verjaardag, universiteit! Op 9 december 1425 vaardigde paus Martinus V de bul uit die in Leuven een universiteit stichtte. Vandaag precies 602 jaar geleden. Erasmus, Vesalius en Mercator passeerden er later. De Oude Universiteit werd op 25 oktober 1797 afgeschaft.'::text, ST_SetSRID(ST_MakePoint(4.70055, 50.87798), 4326), ARRAY['kuleuven', 'leuven', 'dies']::text[], 'capsule'::text, '2027-12-09T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('1968 : aux cris de « Walen buiten » et « Leuven Vlaams », les tensions linguistiques font tomber le gouvernement. La section francophone part pour Louvain-la-Neuve, à une trentaine de km au sud. La loi du 28 mai 1970 donne la personnalité juridique à la KU Leuven et à l''UCLouvain.'::text, ST_SetSRID(ST_MakePoint(4.70055, 50.87802), 4326), ARRAY['leuven', 'louvainlaneuve', '1968']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: hoeveel sterren tel je op de wijzerplaat van de torenklok? Antwoord: 48. Evenveel als de klokken van de oorspronkelijke beiaard van 1928: één per toenmalige Amerikaanse staat, geschonken ter nagedachtenis van Amerikaanse ingenieurs die sneuvelden in de Eerste Wereldoorlog.'::text, ST_SetSRID(ST_MakePoint(4.7068, 50.87791), 4326), ARRAY['kuleuven', 'bib', 'leuven']::text[], 'mystery'::text, NULL::timestamptz, 'Deze toren is een beetje Amerikaans. Kijk omhoog.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Happy Fourth of July from Leuven! This library was inaugurated on 4 July 1928, US Independence Day. It replaced the one burned in 1914, and Herbert Hoover took over the fundraising. 99 years today.'::text, ST_SetSRID(ST_MakePoint(4.7068, 50.87799), 4326), ARRAY['kuleuven', 'library', 'leuven']::text[], 'capsule'::text, '2027-07-04T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Vandaag 87 jaar geleden, op 16 mei 1940, woedde de Slag om Leuven. De bib vatte vuur tijdens artilleriegevechten tussen Duitse en Britse troepen, en beide kampen gaven elkaar de schuld. Na de oorlog werd ze grotendeels volgens de oorspronkelijke plannen heropgebouwd.'::text, ST_SetSRID(ST_MakePoint(4.7068, 50.87803), 4326), ARRAY['leuven', 'wo2', 'bib']::text[], 'capsule'::text, '2027-05-16T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het kunstwerk op de naald heet Totem, van Jan Fabre en staat hier ter gelegenheid van 575 jaar universiteit.'::text, ST_SetSRID(ST_MakePoint(4.70657, 50.87847), 4326), ARRAY['leuven', 'totem', 'kunst']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: welk dier zit hier op de naald, en hoe hoog schat je die naald? Antwoord: een juweelkever, op een naald van 23 meter. Jan Fabre koos zelf deze plek voor de bib, tijdens een wandeling door de stad. Hij noemt de kever het geheugen van de natuur.'::text, ST_SetSRID(ST_MakePoint(4.70657, 50.87851), 4326), ARRAY['leuven', 'totem']::text[], 'mystery'::text, NULL::timestamptz, 'Kijk omhoog. Iets glanzends is hier vastgeprikt.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Dit plein had al veel namen. Leuvenaars zeiden Jeirkarlisse, naar het klooster van de clarissen dat hier stond. Het eerste huis kwam er in 1812, toen het Place Napoléon heette. Daarna werd het de Volksplaats, en na de Tweede Wereldoorlog kreeg het de naam van rector Paulin Ladeuze.'::text, ST_SetSRID(ST_MakePoint(4.70657, 50.87855), 4326), ARRAY['leuven', 'ladeuzeplein']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Hoor je klokken? De beiaard van de bibtoren telt 63 klokken. De eerste werden in 1928 geschonken door zestien Amerikaanse ingenieursverenigingen; in 1983 kwamen er klokken bij. De grootste, de Liberty Bell of Louvain, weegt 7.096 kg.'::text, ST_SetSRID(ST_MakePoint(4.70657, 50.87859), 4326), ARRAY['leuven', 'beiaard', 'kuleuven']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Quand l''université s''est scindée, il a fallu partager les livres. La plupart des ouvrages ont été répartis selon leur cote : les numéros impairs d''un côté, les pairs de l''autre. Leuven et Louvain-la-Neuve numérisent aujourd''hui ensemble l''ancienne collection d''avant 1968.'::text, ST_SetSRID(ST_MakePoint(4.70657, 50.87863), 4326), ARRAY['leuven', 'louvainlaneuve', 'bibliotheque']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op dit plein stonden ooit twee colleges van de Oude Universiteit: de pedagogie Het Varken en het Standonckcollege. Ze werden in de 19de eeuw afgebroken. Sinds de opfrissing van 2020 verwijzen de speelelementen naar de zeven vakken die in de middeleeuwse colleges werden onderwezen.'::text, ST_SetSRID(ST_MakePoint(4.70153, 50.87741), 4326), ARRAY['leuven', 'hogeschoolplein']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: wie staat hier op de sokkel? Lees de naam. Antwoord: André Dumont. Er waren twee bekende André Dumonts, vader en zoon: de vader maakte een geologische kaart van België, de zoon liet in de Kempen boren en vond er steenkool. Welke van de twee hier staat? Zoek het thuis uit.'::text, ST_SetSRID(ST_MakePoint(4.70163, 50.87732), 4326), ARRAY['leuven', 'hogeschoolplein']::text[], 'mystery'::text, NULL::timestamptz, 'Iemand kijkt hier al heel lang uit over het plein.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Hortense Daman, born in Leuven in 1926, joined the resistance at 13 as a courier, hiding messages and weapons in her bike pannier. Arrested in 1944, she survived Ravensbrück. In 2022 she became an honorary citizen of Leuven, and KU Leuven named the former student restaurant of the Pauscollege after her.'::text, ST_SetSRID(ST_MakePoint(4.70153, 50.87745), 4326), ARRAY['leuven', 'history', 'ww2']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Sint-Michielskerk werd gebouwd tussen 1650 en 1666 in witte zandsteen en ijzerzandsteen. In 1944 werd ze bijna volledig verwoest; enkel de gevel bleef wonder boven wonder staan. In 1950 was de heropbouw klaar.'::text, ST_SetSRID(ST_MakePoint(4.70103, 50.87628), 4326), ARRAY['leuven', 'naamsestraat', 'barok']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: op welk stuk kerkmeubilair lijkt deze gevel, en welk type zuilen zie je? Antwoord: op een altaar, met Ionische zuilen, pilasters en friezen. Deze gevel is het enige deel van de kerk dat de verwoesting van 1944 overleefde.'::text, ST_SetSRID(ST_MakePoint(4.70103, 50.87632), 4326), ARRAY['leuven', 'barok']::text[], 'mystery'::text, NULL::timestamptz, 'Deze gevel doet alsof hij binnen hoort.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Atrecht is de Nederlandse naam voor Arras. Nicolaas Ruterius, bisschop van Arras, stichtte dit college in 1508; de kapel werd in 1519 ingewijd. In 1797 schafte het Franse bewind het college af. Sinds 1979 zitten hier diensten van de KU Leuven.'::text, ST_SetSRID(ST_MakePoint(4.70072, 50.87528), 4326), ARRAY['kuleuven', 'naamsestraat']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Riddle: how many stars and heavenly bodies are marked on this iron globe? Answer: 1,888. It is a replica of a globe that Flemish Jesuit Ferdinand Verbiest made for the Chinese imperial court. It weighs 3,850 kg, was a gift from the Chinese government and was inaugurated on 2 June 1989.'::text, ST_SetSRID(ST_MakePoint(4.70088, 50.87524), 4326), ARRAY['kuleuven', 'verbiest', 'china']::text[], 'mystery'::text, NULL::timestamptz, 'A 3,850 kg gift from China is hiding in this courtyard.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Founded by a papal bull of 9 December 1425, the Old University of Leuven counted Erasmus, anatomist Andreas Vesalius, mapmaker Gerardus Mercator and Adrian VI, the future pope, among its alumni and professors. This college, founded in 1508, was suppressed with it in 1797.'::text, ST_SetSRID(ST_MakePoint(4.70072, 50.87532), 4326), ARRAY['kuleuven', 'history', 'leuven']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het Stadspark verbergt een stuk van de middeleeuwse stadsomwalling, gebouwd tussen 1190 en 1235. In 2011 stortte een deel in: tussen het park en de tuinen van de Charles Deberiotstraat zit zo''n drie meter hoogteverschil. De stad bewaarde de stenen om de muur ermee te herbouwen.'::text, ST_SetSRID(ST_MakePoint(4.70363, 50.87567), 4326), ARRAY['leuven', 'stadspark']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: uit welke twee steensoorten is deze toren gebouwd? Kijk naar de kleuren. Antwoord: zandsteen en ijzerzandsteen. De toren en de muurresten horen bij de middeleeuwse stadsomwalling en zijn ruim 800 jaar oud. Hier oefenden ooit boogschutters.'::text, ST_SetSRID(ST_MakePoint(4.70277, 50.87537), 4326), ARRAY['leuven', 'stadspark', 'middeleeuwen']::text[], 'mystery'::text, NULL::timestamptz, 'Deze toren is ouder dan de universiteit. Veel ouder.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('In 1962 kocht de universiteit het Groot Begijnhof. Tussen 1964 en 1989 werd het gerestaureerd, eerst onder leiding van Raymond Lemaire. Nu wonen hier studenten en gastprofessoren, in bijna 100 huizen. Sinds 1998 is het UNESCO-werelderfgoed. Wees stil: hier wordt gestudeerd.'::text, ST_SetSRID(ST_MakePoint(4.69619, 50.871), 4326), ARRAY['leuven', 'begijnhof', 'unesco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op zijn hoogtepunt, rond 1650-1670, woonden hier zo''n 360 begijnen. De meeste huizen zijn 17de-eeuws en in baksteen, enkele vakwerkhuizen dateren uit de 16de eeuw. De laatste begijn, Julia Wielandt, woonde hier meer dan zestig jaar en stierf in 1988.'::text, ST_SetSRID(ST_MakePoint(4.69735, 50.87273), 4326), ARRAY['leuven', 'begijnhof']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: deze kerk heeft geen gewone toren. Wat staat er dan op het dak? Antwoord: een dakruiter, een slank torentje op de nok, met een beiaard: 16 klokken, waar er in 2009 nog 29 bijkwamen. Binnen vond men bij de restauratie laatmiddeleeuwse muurschilderingen.'::text, ST_SetSRID(ST_MakePoint(4.69748, 50.87139), 4326), ARRAY['leuven', 'begijnhof', 'beiaard']::text[], 'mystery'::text, NULL::timestamptz, 'Deze kerk heeft geen toren, maar maakt wel muziek.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De universiteit legde in 1738 een kruidtuin aan voor haar geneeskundestudenten: de oudste botanische tuin van België. De huidige tuin ligt op de grond van een afgebroken kapucijnenklooster en is sinds 1835 van de stad.'::text, ST_SetSRID(ST_MakePoint(4.68894, 50.87823), 4326), ARRAY['leuven', 'kruidtuin']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De familie de Croÿ kocht dit domein in 1445; Antoine de Croÿ begon in 1455 aan het huidige kasteel. In 1612 ging het naar de familie Arenberg. Vandaag is het het hoofdgebouw van de faculteit Ingenieurswetenschappen, en in het vroegere celestijnenklooster zit de campusbib.'::text, ST_SetSRID(ST_MakePoint(4.68306, 50.86333), 4326), ARRAY['kuleuven', 'arenberg', 'heverlee']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Deze Dwaaltuin, een doolhof met klimplanten op roosters, is van het ontwerpduo Gijs Van Vaerenbergh, zelf oud-studenten van de KU Leuven. Hij hoort bij de viering van 600 jaar universiteit in 2025.'::text, ST_SetSRID(ST_MakePoint(4.68103, 50.86278), 4326), ARRAY['kuleuven', 'arenberg', '600jaar']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le 2 février 1971, le roi Baudouin assistait à la pose de la première pierre de l''UCLouvain à Louvain-la-Neuve. Lors de la scission de 1968, ce château d''Arenberg est resté à la KU Leuven, qui y loge aujourd''hui sa faculté d''ingénieurs. 56 ans plus tard : deux universités, une histoire.'::text, ST_SetSRID(ST_MakePoint(4.68306, 50.86337), 4326), ARRAY['louvainlaneuve', 'leuven', '1968']::text[], 'capsule'::text, '2027-02-02T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Hertog Godfried I stichtte de Abdij van Park in 1129 voor de norbertijnen. In 1797 werd ze opgeheven; de kerk werd gered omdat ze parochiekerk werd. Visit Leuven noemt ze de best bewaarde abdij van België, op 42 hectare beschermd natuurgebied.'::text, ST_SetSRID(ST_MakePoint(4.71436, 50.8643), 4326), ARRAY['leuven', 'abdijvanpark', 'heverlee']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Vanaf 1750 groeven 500 boeren uit de Ardennen de vaart naar Mechelen, zo''n 30 km. Landvoogd Karel van Lorreinen gaf met een zilveren spade de eerste spadesteek. In 1752 stroomde het eerste water. De Vaartkom is de scherpe bocht die het kanaal hier maakt.'::text, ST_SetSRID(ST_MakePoint(4.70265, 50.88806), 4326), ARRAY['leuven', 'vaartkom']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
