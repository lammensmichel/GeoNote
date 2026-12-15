-- Contenu de depart du compte officiel GeoNote (tickets #18 et #79).
-- FICHIER GENERE, ne pas modifier a la main. Commande et regles :
-- docs/migrations.md, section « Contenu de depart par migration ».
-- Une fois fusionnee, cette migration ne change plus : une correction du
-- contenu passe par seedcontent (docs/contenu-depart.md).
--
-- Additive : seulement des INSERT. Relancer cette migration, ou lancer
-- ensuite seedcontent -apply, n'ajoute rien (meme regle de doublon).
-- Messages publics qui n'expirent pas ; mysteres : rayon 50 m et accroche.
-- Fichiers lus : bruxelles.csv (40) liege.csv (29) louvain-la-neuve.csv (35) namur.csv (33) ; total 137 message(s).

-- Compte officiel : cree seulement si aucun compte n'a le role 'official'.
-- Pas de mot de passe (connexion refusee), adresse en .invalid (aucun
-- courrier possible). Nom ou adresse deja pris : rien n'est cree, et les
-- messages ci-dessous ne sont pas inseres non plus.
INSERT INTO users (username, email, password_hash, role)
SELECT 'GeoNote', 'officiel@geonote.invalid', '', 'official'
WHERE NOT EXISTS (SELECT 1 FROM users WHERE role = 'official')
ON CONFLICT DO NOTHING;

-- bruxelles.csv
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ces deux étangs (environ 700 m bout à bout) sont ce qui reste des marais de la vallée du Maelbeek, asséchés au XIXe siècle. Au Moyen Âge, le duc Henri Ier de Brabant les avait offerts à l''abbaye de la Cambre, tout au bout de la promenade.'::text, ST_SetSRID(ST_MakePoint(4.37333, 50.82361), 4326), ARRAY['ixelles', 'etangs', 'nature']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Abbaye fondée vers 1196 par Gisèle, une noble bruxelloise, avec les moines de Villers. Pillée et incendiée en 1381, elle doit l''essentiel de son allure actuelle au XVIIIe siècle. L''Institut géographique national y a eu ses bureaux de 1871 à 2020, et l''école d''arts visuels La Cambre y forme encore des artistes.'::text, ST_SetSRID(ST_MakePoint(4.37417, 50.81889), 4326), ARRAY['ixelles', 'lacambre', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Dit "pakketboot"-gebouw van Joseph Diongre (wedstrijd 1933, open in 1938) was het huis van het NIR, de eerste nationale omroep van België. Studio 4 heeft een van de beste akoestieken ter wereld: de soundtracks van The Aviator en The Artist werden hier opgenomen. Sinds 2002 is het een cultuurhuis.'::text, ST_SetSRID(ST_MakePoint(4.37278, 50.82667), 4326), ARRAY['elsene', 'flagey', 'artdeco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : regarde l''église au bout de la place. Elle porte le nom que la place avait avant… lequel ? Réponse : Sainte-Croix. La place Sainte-Croix a été rebaptisée en 1937 en l''honneur d''Eugène Flagey, bourgmestre d''Ixelles. Et au milieu du XIXe siècle, un des étangs couvrait encore cet endroit : tu aurais eu les pieds dans l''eau.'::text, ST_SetSRID(ST_MakePoint(4.37222, 50.82778), 4326), ARRAY['ixelles', 'flagey', 'histoire']::text[], 'mystery'::text, NULL::timestamptz, 'Cette place a changé de nom en 1937… et au XIXe siècle, tu aurais eu les pieds dans l''eau.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('L''église Sainte-Croix a été bâtie en style néogothique entre 1859 et 1865… sur un sol humide et sablonneux. Résultat : instabilité, reconstruction partielle, et l''allure Art déco qu''elle a prise au début des années 1940. Un bâtiment qui a littéralement bougé avec son quartier.'::text, ST_SetSRID(ST_MakePoint(4.37297, 50.82606), 4326), ARRAY['ixelles', 'flagey', 'artdeco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce musée communal a ouvert le 31 mai 1892 dans un ancien abattoir reconverti. Sa collection compte des centaines d''affiches, de la Belle Époque aux années 1950, dont presque toutes celles de Toulouse-Lautrec.'::text, ST_SetSRID(ST_MakePoint(4.37222, 50.83167), 4326), ARRAY['ixelles', 'musee', 'toulouselautrec']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('In 1850 sloot de schilder Antoine Wiertz een akkoord met de Belgische staat: die liet zijn reusachtige atelier bouwen, en na zijn dood kreeg de staat de hele collectie. Sinds 1868 hoort dit atelier-museum bij de Koninklijke Musea voor Schone Kunsten. Zoek "De voortijdige begrafenis" eens op… griezelig.'::text, ST_SetSRID(ST_MakePoint(4.37583, 50.83722), 4326), ARRAY['elsene', 'wiertz', 'museum']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le sculpteur Constantin Meunier a vécu et travaillé dans cette maison-atelier de 1900 à 1905. L''État l''a achetée en 1936 et en a fait un musée en 1939. Environ 700 œuvres et documents y racontent la Belgique industrielle et sociale de 1875 à 1905, dont la célèbre sculpture La Mine.'::text, ST_SetSRID(ST_MakePoint(4.36722, 50.81917), 4326), ARRAY['ixelles', 'meunier', 'sculpture']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Septembre 1891 : le général Boulanger, ancien ministre français de la Guerre exilé en Belgique, se suicide ici sur la tombe de sa maîtresse, Mme de Bonnemains. Le cimetière abrite aussi Charles De Coster, Antoine Wiertz, Eugène Ysaÿe, Marcel Broodthaers… et des tombes dessinées par Victor Horta.'::text, ST_SetSRID(ST_MakePoint(4.39194, 50.815), 4326), ARRAY['ixelles', 'cimetiere', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: wie staat er op de sokkel in het midden van het plein? Antwoord: John Cockerill, de Brits-Belgische industrieel, door beeldhouwer Armand Cattier. Het plein werd tussen 1855 en 1861 aangelegd voor het station van de Leopoldswijk. Vandaag noemen eurocraten het gewoon "Plux".'::text, ST_SetSRID(ST_MakePoint(4.3725, 50.83917), 4326), ARRAY['elsene', 'plux', 'europa']::text[], 'mystery'::text, NULL::timestamptz, 'Wie houdt hier al sinds de 19de eeuw de wacht tussen de eurocraten?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : compte les étages de cette tour en gradins. Combien ? Réponse : 17. La Résidence de la Cambre, de Marcel Peeters, est présentée comme le premier gratte-ciel de Bruxelles. Inspirée de l''Art déco new-yorkais, on la surnomme « tour Chicago ». Classée depuis 2005.'::text, ST_SetSRID(ST_MakePoint(4.37804, 50.81731), 4326), ARRAY['ixelles', 'artdeco', 'gratteciel']::text[], 'mystery'::text, NULL::timestamptz, 'Le tout premier gratte-ciel de Bruxelles se dresse ici. Sauras-tu le mesurer à l''œil nu ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : la façade est couverte de grandes images gravées dans un enduit coloré. Comment s''appelle cette technique ? Réponse : le sgraffite. Paul Hankar a dessiné cette maison en 1897 pour le peintre Albert Ciamberlani. Sa façade fait 12 m de large, deux fois celle d''une maison bruxelloise classique.'::text, ST_SetSRID(ST_MakePoint(4.35972, 50.82784), 4326), ARRAY['ixelles', 'artnouveau', 'hankar']::text[], 'mystery'::text, NULL::timestamptz, 'Cette façade est deux fois plus large que ses voisines… et elle raconte des histoires en images.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('1893 : Victor Horta construit ici l''hôtel Tassel pour Émile Tassel, professeur à l''ULB. Cage d''escalier baignée de lumière sous une verrière, décor végétal partout : c''est considéré comme l''acte de naissance de l''Art nouveau. Inscrit au patrimoine mondial de l''UNESCO depuis 2000.'::text, ST_SetSRID(ST_MakePoint(4.36203, 50.82778), 4326), ARRAY['artnouveau', 'horta', 'unesco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Pour Armand Solvay, fils de l''industriel Ernest Solvay, Victor Horta a tout dessiné à partir de 1895 : des meubles… jusqu''à la sonnette. Le peintre pointilliste Théo van Rysselberghe a participé au décor de l''escalier. Patrimoine mondial de l''UNESCO depuis 2000.'::text, ST_SetSRID(ST_MakePoint(4.36547, 50.82637), 4326), ARRAY['artnouveau', 'horta', 'unesco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('L''architecte Paul Hankar s''est construit cette maison en 1893, la même année que l''hôtel Tassel de Horta : les deux sont considérés comme les premiers bâtiments Art nouveau. Les sgraffites de la façade sont d''Albert Ciamberlani. Au n°48 de la même rue, côté Ixelles, il signera aussi l''hôtel Ciamberlani (1897).'::text, ST_SetSRID(ST_MakePoint(4.35778, 50.82722), 4326), ARRAY['saintgilles', 'artnouveau', 'hankar']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Victor Horta a construit ici sa propre maison et son atelier entre 1898 et 1901. Rampes en fer, verrière au-dessus de l''escalier, sgraffite géant… Classée UNESCO en 2000, restaurée en profondeur jusqu''en 2013, elle a reçu le prix Europa Nostra en 2014.'::text, ST_SetSRID(ST_MakePoint(4.35472, 50.82417), 4326), ARRAY['saintgilles', 'horta', 'artnouveau']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Bon anniversaire Victor ! Victor Horta est né à Gand le 6 janvier 1861. Il a fait de cette maison de la rue Américaine son atelier et son chez-soi, et repose aujourd''hui au cimetière d''Ixelles. Aujourd''hui, fais le tour du bloc et cherche les ferronneries qui ondulent comme des plantes.'::text, ST_SetSRID(ST_MakePoint(4.35472, 50.82421), 4326), ARRAY['horta', 'saintgilles', 'artnouveau']::text[], 'capsule'::text, '2027-01-06T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het enige art-nouveauhuis van architect Jules Brunfaut (gebouwd in 1903-1904), gebouwd voor zijn jeugdvriend Édouard Hannon, ingenieur én fotograaf. Binnen: fresco''s van Paul-Albert Baudouin en een glasraam van Raphaël Évaldre. Sinds 2023 is het een museum, gerund door het team van het Hortamuseum.'::text, ST_SetSRID(ST_MakePoint(4.35222, 50.82083), 4326), ARRAY['sintgillis', 'artnouveau', 'hannon']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('On dirait un château français, mais c''est une maison communale : Albert Dumont l''a bâtie entre 1900 et 1904 en style néo-Renaissance française. Le bourgmestre Maurice Van Meenen, dont la place porte le nom, a porté ce projet. Elle paraît d''ailleurs plus grande qu''elle ne l''est.'::text, ST_SetSRID(ST_MakePoint(4.34583, 50.82444), 4326), ARRAY['saintgilles', 'patrimoine', 'architecture']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ouverte en 1884 sur des plans de Joseph Jonas Dumont. En 14-18, l''occupant y enferme Edith Cavell, Gabrielle Petit, Louise de Bettignies. Début septembre 1944, cheminots et résistants font échouer le « train fantôme » qui devait déporter 1 600 prisonniers politiques et prisonniers de guerre alliés.'::text, ST_SetSRID(ST_MakePoint(4.3475, 50.82139), 4326), ARRAY['saintgilles', 'histoire', 'resistance']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('12 octobre 1915 : l''infirmière britannique Edith Cavell, détenue ici à Saint-Gilles, est fusillée au Tir national. Elle avait été la première directrice de l''école d''infirmières fondée par Antoine Depage à Ixelles. Aujourd''hui, une pensée pour elle et pour toutes les résistantes passées par ces cellules.'::text, ST_SetSRID(ST_MakePoint(4.3475, 50.82143), 4326), ARRAY['saintgilles', 'cavell', 'memoire']::text[], 'capsule'::text, '2027-10-12T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: daal af in het premetrostation onder het plein. Welke tekst staat, in het Frans én het Nederlands, op de blauwe tegels? Antwoord: de Universele Verklaring van de Rechten van de Mens. Het kunstwerk "Dyad" is van Françoise Schein; het station opende op 3 december 1993.'::text, ST_SetSRID(ST_MakePoint(4.34528, 50.83056), 4326), ARRAY['sintgillis', 'kunst', 'mensenrechten']::text[], 'mystery'::text, NULL::timestamptz, 'Onder je voeten staat een tekst die de hele wereld aangaat. In twee talen.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('L''église Saint-Gilles actuelle a été dessinée par Victor Besme dans les années 1860. Elle remplace une église commencée en 1595, elle-même bâtie après la démolition, en 1578, de l''édifice du XIIIe siècle… pour renforcer les fortifications de Bruxelles. Trois églises successives au même endroit !'::text, ST_SetSRID(ST_MakePoint(4.34375, 50.8306), 4326), ARRAY['saintgilles', 'parvis', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : descends dans la station et observe les ferronneries et vitraux signés Horta. De quels bâtiments disparus viennent-ils ? Réponse : de la Maison du Peuple et de l''hôtel Aubecq, démolis dans les années 1950 et 1960. Des fragments sauvés d''un Art nouveau perdu.'::text, ST_SetSRID(ST_MakePoint(4.3458, 50.8261), 4326), ARRAY['saintgilles', 'horta', 'artnouveau']::text[], 'mystery'::text, NULL::timestamptz, 'Sous la chaussée, des morceaux d''un chef-d''œuvre disparu t''attendent.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : une rangée entière de façades, un seul architecte, aucune identique. Au n°19, quels animaux décorent le sgraffite ? Réponse : des oiseaux. Ernest Blérot a dessiné toute la rangée au début du XXe siècle. Va voir aussi le balcon du n°9 et la porte du n°21 aux ferronneries florales.'::text, ST_SetSRID(ST_MakePoint(4.3439, 50.83176), 4326), ARRAY['saintgilles', 'artnouveau', 'blerot']::text[], 'mystery'::text, NULL::timestamptz, 'Une rangée de façades, un seul architecte, aucune identique. Ouvre l''œil !'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Gebouwd in 1381-1383: de Hallepoort is het enige overblijfsel van de tweede stadsomwalling van Brussel, die zeven poorten telde. Architect Henri Beyaert gaf haar in 1868-1871 een neogotisch jasje. Ze was al militaire gevangenis, graanschuur en douanepost, en Bruegel schilderde haar rond 1565-1568.'::text, ST_SetSRID(ST_MakePoint(4.34472, 50.83306), 4326), ARRAY['hallepoort', 'middeleeuwen', 'sintgillis']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('L''écrivain argentin Julio Cortázar est né le 26 août 1914 à Ixelles, au 116 avenue Louis Lepoutre, juste à côté : son père travaillait pour la diplomatie argentine. Ce buste, inauguré le 26 mai 2005, rappelle qu''un géant de la littérature latino-américaine a poussé son premier cri ici.'::text, ST_SetSRID(ST_MakePoint(4.35523, 50.81764), 4326), ARRAY['ixelles', 'cortazar', 'litterature']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('26 août : joyeux anniversaire, Julio Cortázar ! L''auteur argentin est né le 26 août 1914 au 116 avenue Louis Lepoutre, à deux pas de ce buste. Aujourd''hui, lis-lui une nouvelle sur un banc de la place : c''est l''hommage idéal.'::text, ST_SetSRID(ST_MakePoint(4.35523, 50.81768), 4326), ARRAY['cortazar', 'ixelles', 'litterature']::text[], 'capsule'::text, '2027-08-26T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le baron Louis Empain a 21 ans quand il commande cette villa Art déco à l''architecte suisse Michel Polak (1930-1934). Réquisitionnée par l''armée allemande en 1943, elle devient ensuite l''ambassade d''URSS. Acquise en 2007 par la Fondation Boghossian, restaurée en 2009-2010, elle est aujourd''hui ouverte au public.'::text, ST_SetSRID(ST_MakePoint(4.3842, 50.80748), 4326), ARRAY['artdeco', 'ulb', 'villaempain']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('En 1922, l''ULB et la Ville de Bruxelles décident d''installer l''université au Solbosch ; les premiers cours y ont lieu en 1923. Le Bâtiment A, avec sa tour d''environ 50 m, est d''Alexis Dumont (1924-1928). Le terrain ? Celui de l''Exposition universelle de 1910, devenu avenue des Nations puis avenue Franklin Roosevelt en 1945.'::text, ST_SetSRID(ST_MakePoint(4.3811, 50.81174), 4326), ARRAY['ulb', 'solbosch', 'campus']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Bonne Saint-V ! Chaque 20 novembre, l''ULB fête sa fondation en 1834 par Théodore Verhaegen. Le nom « Saint-Verhaegen » apparaît dès 1843. La fête a été annulée huit fois dans son histoire, et elle est inscrite depuis 2019 au patrimoine culturel immatériel bruxellois.'::text, ST_SetSRID(ST_MakePoint(4.3811, 50.81178), 4326), ARRAY['saintv', 'ulb', 'folklore']::text[], 'capsule'::text, '2027-11-20T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Op de VUB-campus loopt een verzetsdreef met de portretten van 25 Belgische verzetshelden, ingehuldigd op 8 mei 2024: Andrée de Jongh, Youra Livchitz, Jean Burgers… Na de sluiting van de universiteit op 25 november 1941 richtten een dertigtal docenten en studenten de sabotagegroep Groupe G op.'::text, ST_SetSRID(ST_MakePoint(4.39338, 50.82186), 4326), ARRAY['vub', 'verzet', 'herinnering']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('28 mei 1970: de wet maakt de splitsing officieel. De Vrije Universiteit Brussel en de ULB worden twee aparte universiteiten, maar delen nog altijd het vrij onderzoek en het motto "Scientia vincere tenebras": de duisternis overwinnen door de wetenschap. Proficiat, VUB!'::text, ST_SetSRID(ST_MakePoint(4.39338, 50.8219), 4326), ARRAY['vub', 'ulb', 'geschiedenis']::text[], 'capsule'::text, '2027-05-28T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le quartier doit son nom à Matonge, à Kinshasa. Son cœur s''est formé à la fin des années 1950 autour de la Maisaf, une résidence pour étudiants venus du Congo belge. Chaque année depuis 2001, le festival Matongé en Couleurs y célèbre les cultures africaines.'::text, ST_SetSRID(ST_MakePoint(4.36413, 50.83707), 4326), ARRAY['ixelles', 'matonge', 'cultures']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : à l''angle de cette maison, que fait la femme du grand bas-relief sculpté ? Réponse : elle file : c''est « La Fileuse » de Victor Rousseau, allégorie du Temps. Maison Art nouveau commandée en 1902 à Jules Brunfaut et construite en 1903-1904 pour l''ingénieur Édouard Hannon ; vitrail de Raphaël Évaldre côté avenue de la Jonction.'::text, ST_SetSRID(ST_MakePoint(4.35222, 50.82087), 4326), ARRAY['saintgilles', 'artnouveau', 'patrimoine']::text[], 'mystery'::text, NULL::timestamptz, 'Une femme de pierre travaille ici depuis 1904 sans jamais s''arrêter. À quoi ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : de quelle couleur est le granit qui forme le soubassement de cet hôtel de ville ? Réponse : rose, du granit des Vosges. Ce « château » a été dessiné par Albert Dumont, construit de 1900 à 1904 et classé en 1988.'::text, ST_SetSRID(ST_MakePoint(4.34583, 50.82447), 4326), ARRAY['saintgilles', 'patrimoine', 'architecture']::text[], 'mystery'::text, NULL::timestamptz, 'Un château à la française pour une commune bruxelloise : regarde bien ses pieds.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : de quoi sont revêtues les façades de cette villa Art déco ? Réponse : de granit poli. Michel Polak l''a construite de 1930 à 1934 pour Louis Empain, avec des parements de pierres coûteuses venues du monde entier.'::text, ST_SetSRID(ST_MakePoint(4.3842, 50.80752), 4326), ARRAY['bruxelles', 'artdeco', 'patrimoine']::text[], 'mystery'::text, NULL::timestamptz, 'Une villa des années 1930 qui brille sans une goutte de peinture. Son secret ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: waaruit zijn de slanke zuilen rond het grote erkerraam van deze gevel gemaakt? Antwoord: uit ijzer. Victor Horta tekende dit huis in 1892-1893 voor professor Émile Tassel en koos voor de zuilen ijzer in plaats van steen. Het staat op de UNESCO-werelderfgoedlijst.'::text, ST_SetSRID(ST_MakePoint(4.36222, 50.82806), 4326), ARRAY['brussel', 'artnouveau', 'horta']::text[], 'mystery'::text, NULL::timestamptz, 'In 1893 koos een jonge architect hier een verrassend materiaal. Zie jij welk?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: welk deel van deze kerk is ruim 250 jaar ouder dan de rest? Antwoord: de barokke voorgevel. Hij stond op de Augustijnenkerk (1642) in het centrum, werd bij de afbraak (1893-94) voor het De Brouckèreplein steen voor steen afgebroken en hier weer opgebouwd.'::text, ST_SetSRID(ST_MakePoint(4.35848, 50.82512), 4326), ARRAY['elsene', 'barok', 'erfgoed']::text[], 'mystery'::text, NULL::timestamptz, 'Deze kerk draagt een gevel die al eens verhuisd is. Van waar?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Raadsel: Victor Horta bouwde hier op twee percelen naast elkaar. Wat zette hij naast zijn woonhuis? Antwoord: zijn atelier. Gebouwd van 1898 tot 1901, met fijne ijzeren balustrades op de stenen gevel; sinds 2000 UNESCO-werelderfgoed.'::text, ST_SetSRID(ST_MakePoint(4.35567, 50.82422), 4326), ARRAY['sintgillis', 'artnouveau', 'horta']::text[], 'mystery'::text, NULL::timestamptz, 'Twee gevels, één man, één droom. Wat verborg hij in het tweede pand?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));

-- liege.csv
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Montagne de Bueren : 374 marches, construites vers 1880. Le nom honore Vincent de Bueren, qui a défendu Liège contre Charles le Téméraire en 1468. En 2013, un média américain l''a classée n°1 des escaliers les plus extrêmes. En 2020, un aventurier l''a montée 135 fois pour simuler l''Everest. Toi, tu t''arrêtes à combien ?'::text, ST_SetSRID(ST_MakePoint(5.57722, 50.64833), 4326), ARRAY['liege', 'bueren']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Gare des Guillemins, signée Santiago Calatrava, inaugurée le 18 septembre 2009 : une arche de 160 m de long et 32 m de haut, en acier, verre et béton blanc. Elle a coûté 312 millions d''euros. La toute première gare ici date du 1er mai 1842. Lève les yeux avant de courir après ton train.'::text, ST_SetSRID(ST_MakePoint(5.56694, 50.62472), 4326), ARRAY['liege', 'guillemins']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Tu marches sur une cathédrale. Jusqu''en 1794, la cathédrale Saint-Lambert se dressait ici : 96 m de long, 37 m de large. Démolie à partir de 1794, rasée complètement en 1827. Ses fondations sont conservées juste sous tes pieds, à l''Archéoforum, sur 3725 m².'::text, ST_SetSRID(ST_MakePoint(5.57361, 50.64528), 4326), ARRAY['liege', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Dans la collégiale Saint-Barthélemy dort un chef-d''œuvre : des fonts baptismaux coulés entre 1107 et 1118, posés sur douze bœufs (deux ont disparu). Traditionnellement attribués à Renier de Huy. L''église elle-même, en grès houiller, a été restaurée en 2006 avec 10 000 pierres remplacées.'::text, ST_SetSRID(ST_MakePoint(5.58298, 50.64795), 4326), ARRAY['liege', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Deze hangbrug over de Maas heet La Belle Liégeoise, ingehuldigd in mei 2016, 294 meter lang. De naam eert Théroigne de Méricourt, bijgenaamd ''la belle Liégeoise'', een vrouw uit de Franse Revolutie. Ze verbindt het station Guillemins met het park van La Boverie.'::text, ST_SetSRID(ST_MakePoint(5.57356, 50.62777), 4326), ARRAY['luik', 'liege']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('This 52 m tower is the Cybernetic Tower by Nicolas Schöffer, designed in 1961. Its sensors measured sound, light, humidity and wind. It was shut down in 1970 and switched back on in 2016, after more than 45 years of silence.'::text, ST_SetSRID(ST_MakePoint(5.57484, 50.62913), 4326), ARRAY['liege', 'publicart']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('La Boverie, c''est l''ancien Palais des Beaux-Arts construit pour l''Exposition universelle de 1905, au bout d''une île de la Meuse. Rouvert en mai 2016. On y trouve des œuvres que les nazis avaient déclarées art dégénéré, dont des toiles rapportées de la vente de Lucerne par une délégation liégeoise.'::text, ST_SetSRID(ST_MakePoint(5.5775, 50.62747), 4326), ARRAY['liege', 'boverie']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Avant d''être la Cité Miroir, c''étaient les Bains et thermes de la Sauvenière, œuvre de l''architecte Georges Dedoyard : chantier lancé en 1938, fini en 1942. Deux piscines sous une voûte en béton translucide, 1250 places pour le public, un abri antiaérien pour 400 personnes. Centre culturel depuis 2014.'::text, ST_SetSRID(ST_MakePoint(5.56796, 50.6436), 4326), ARRAY['liege', 'architecture']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Welcome to an open-air museum that never closes. Since 1977, about 120 artworks have been built into the Sart-Tilman campus, around 30 of them indoors. Between two lectures, pick a path and go hunting for sculptures.'::text, ST_SetSRID(ST_MakePoint(5.56561, 50.58493), 4326), ARRAY['uliege', 'sarttilman']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Terrasses des Minimes : un bout des Coteaux de la Citadelle, poumon vert à deux pas du centre. Accès par le 38 rue Pierreuse. Zone calme : on y vient pour la vue, pas pour le son.'::text, ST_SetSRID(ST_MakePoint(5.57483, 50.64738), 4326), ARRAY['liege', 'coteaux']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('D''ici, tout Liège à tes pieds. Les Coteaux de la Citadelle gardent des restes de remparts du XIIIe siècle et les terrasses des chevaliers Teutoniques. Cinq sentiers balisés et trois étoiles dans un grand guide touristique.'::text, ST_SetSRID(ST_MakePoint(5.5791, 50.65014), 4326), ARRAY['liege', 'coteaux']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Sint-Jacobskerk werd in 1015 gesticht door prins-bisschop Balderik II. Kijk binnen omhoog: het gewelf van het middenschip telt meer dan 150 sluitstenen. Het renaissanceportaal uit 1558 wordt toegeschreven aan Lambert Lombard.'::text, ST_SetSRID(ST_MakePoint(5.57043, 50.63699), 4326), ARRAY['luik', 'liege']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le cœur de Grétry, compositeur né à Liège, repose dans le socle de cette statue. Après un long procès, il revint à Liège en septembre 1828. La statue, inaugurée en 1842 place de l''Université (aujourd''hui place du XX-Août), est arrivée devant l''Opéra en 1866. Le corps de Grétry, lui, est resté à Paris, au Père-Lachaise.'::text, ST_SetSRID(ST_MakePoint(5.5703, 50.64329), 4326), ARRAY['liege', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Het stadhuis van Luik, bijgenaamd La Violette, staat sinds 1714 aan de Place du Marché, in Maaslandse barokstijl. Sinds 2002 is het erkend als uitzonderlijk erfgoed van Wallonië. Een bezoek is gratis.'::text, ST_SetSRID(ST_MakePoint(5.57596, 50.64508), 4326), ARRAY['luik', 'liege']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le Musée de la Vie wallonne, fondé en 1913, garde près de 6000 objets, dont presque 600 marionnettes. Son théâtre joue des spectacles de marionnettes liégeoises traditionnels depuis 1931. Tchantchès n''est jamais loin.'::text, ST_SetSRID(ST_MakePoint(5.57639, 50.64701), 4326), ARRAY['liege', 'folklore']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('La collégiale Saint-Jean l''Évangéliste a été fondée par l''évêque Notger vers 980 et consacrée en 987. Plus de mille ans de pierre, à deux pas de la place Xavier-Neujean. Pense à lever les yeux en passant.'::text, ST_SetSRID(ST_MakePoint(5.56734, 50.64304), 4326), ARRAY['liege', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le pont de Fragnée a été construit comme accès royal à l''Exposition universelle de 1905, et rappelle le pont Alexandre III à Paris. Ses anges à trompette, les Renommées, trônent sur quatre hautes colonnes. Dynamité en 1940, il a gardé ses colonnes.'::text, ST_SetSRID(ST_MakePoint(5.58065, 50.62124), 4326), ARRAY['liege', 'meuse']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Sur le domaine du Sart-Tilman, l''allée qui mène au château de Colonster est une galerie à ciel ouvert : Ange Vert de Freddy Wybaux en céramique, une composition en inox de Thierry Bontridder, et La Joie de vivre de Rik Wouters, un bronze qui semble défier la gravité.'::text, ST_SetSRID(ST_MakePoint(5.59622, 50.57903), 4326), ARRAY['uliege', 'sarttilman']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : lève les yeux vers le haut du Perron. Qui sont les trois figures, et que portent-elles ? Réponse : les trois Grâces portant une pomme de pin, sculptées par Jean Del Cour (ajoutées en 1697). La pomme de pin symbolise les libertés de la ville. L''original est au Grand Curtius.'::text, ST_SetSRID(ST_MakePoint(5.57578, 50.64559), 4326), ARRAY['liege', 'perron']::text[], 'mystery'::text, NULL::timestamptz, 'Trois silhouettes veillent sur la place. Lève les yeux.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : regarde la fontaine en face du numéro 46 de la rue Hors-Château : quels animaux alimentent les bassins ? Réponse : des dauphins. La fontaine date de 1634, et la statue en bronze de saint Jean-Baptiste, signée Jean Del Cour, a été ajoutée en 1667.'::text, ST_SetSRID(ST_MakePoint(5.57812, 50.64696), 4326), ARRAY['liege', 'horschateau']::text[], 'mystery'::text, NULL::timestamptz, 'Une fontaine baroque cache des animaux marins.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : lève les yeux vers la statue de la fontaine du Vinâve d''Île : que tient la Vierge dans ses bras ? Réponse : l''Enfant Jésus. C''est l''œuvre du sculpteur liégeois Jean Del Cour (1631-1707).'::text, ST_SetSRID(ST_MakePoint(5.57137, 50.64127), 4326), ARRAY['liege', 'delcour']::text[], 'mystery'::text, NULL::timestamptz, 'Une statue de Del Cour veille sur cette place.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : côté Outremeuse du pont des Arches, trouve le bas-relief en granit de Louis Dupont (1949) : quel cheval sort de la Meuse ? Réponse : Bayard, le cheval des Quatre fils Aymon. La Nativité y est sculptée aussi. Le pont actuel, signé Dedoyard, date de 1947.'::text, ST_SetSRID(ST_MakePoint(5.57937, 50.64353), 4326), ARRAY['liege', 'outremeuse']::text[], 'mystery'::text, NULL::timestamptz, 'Un cheval légendaire sort de la pierre.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : lis le nom gravé sur le monument : qui est ce savant ? Réponse : André Dumont (1809-1857), géologue liégeois qui a dressé la carte géologique de la Belgique, recteur de l''université de 1855 à sa mort. Statue d''Eugène Simonis, inaugurée par Léopold II le 15 juillet 1866.'::text, ST_SetSRID(ST_MakePoint(5.57512, 50.64086), 4326), ARRAY['uliege', 'liege']::text[], 'mystery'::text, NULL::timestamptz, 'Un savant de bronze garde la place de l''université.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : observe bien ce dompteur de taureau : qu''est-ce qui a fait scandale en 1881 ? Réponse : il est nu. La presse catholique s''est indignée, les étudiants ont défendu le sculpteur Léon Mignon et adopté le taureau comme mascotte. Chaque année à la Saint-Torè, les attributs de l''animal sont peints.'::text, ST_SetSRID(ST_MakePoint(5.56991, 50.63315), 4326), ARRAY['liege', 'uliege', 'saintore']::text[], 'mystery'::text, NULL::timestamptz, 'Une statue qui a choqué Liège.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce 15 août, Outremeuse fête un siècle ! Les fêtes du 15 août ont été créées en 1927 : 2027, c''est le centenaire. Au programme chaque année : procession de la Vierge noire, messe et sermon en wallon, cortège des géants avec Tchantchès et Nanesse, puis l''enterrement de Matî l''Ohê le 16.'::text, ST_SetSRID(ST_MakePoint(5.5848, 50.64098), 4326), ARRAY['liege', 'outremeuse', '15aout']::text[], 'capsule'::text, '2027-08-15T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Il y a 210 ans, le 25 septembre 1817, l''université de Liège était officiellement inaugurée dans l''ancienne église des Jésuites, avec 259 étudiants et quatre facultés. La salle académique de 1824 a été bâtie à sa place. Joyeux anniversaire, ULiège.'::text, ST_SetSRID(ST_MakePoint(5.57532, 50.64085), 4326), ARRAY['uliege', 'liege']::text[], 'capsule'::text, '2027-09-25T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Fête-Dieu aujourd''hui ! Cette fête est née ici : en 1246, l''évêque Robert l''institue pour son diocèse et les chanoines de Saint-Martin la célèbrent pour la première fois, sur l''inspiration de sainte Julienne. En 1264, le pape Urbain IV l''étend à toute l''Église.'::text, ST_SetSRID(ST_MakePoint(5.56421, 50.64434), 4326), ARRAY['liege', 'histoire']::text[], 'capsule'::text, '2027-05-27T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Nuit du 29 octobre 1468 : des Franchimontois (600, dit la tradition), menés par Vincent de Bueren et Gossuin de Streel, tentent un coup de force contre Charles le Téméraire et Louis XI, aux portes de Liège. C''est un échec. Contrairement à la légende, ils ne sont pas passés par cet escalier : il date du XIXe siècle et leur rend hommage.'::text, ST_SetSRID(ST_MakePoint(5.57791, 50.64765), 4326), ARRAY['liege', 'bueren', 'histoire']::text[], 'capsule'::text, '2027-10-29T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('8 mai 1955 : inauguration du Monument national à la Résistance, dans le parc d''Avroy. Deux groupes sculptés par Louis Dupont : la résistance armée et la résistance intellectuelle, et une urne en bronze aux armes des neuf provinces. Arrête-toi un instant.'::text, ST_SetSRID(ST_MakePoint(5.56927, 50.63288), 4326), ARRAY['liege', 'memoire']::text[], 'capsule'::text, '2027-05-08T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));

-- louvain-la-neuve.csv
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le 21 mai 1985, Jean-Paul II a parlé ici devant quelque 30 000 personnes. La présidente des étudiants s''est écartée de son texte pour l''interpeller ; il aurait salué son courage en privé. Arrivé en hélicoptère, il a atterri sur un pont rebaptisé depuis « Pont du Pape ».'::text, ST_SetSRID(ST_MakePoint(4.61154, 50.6694), 4326), ARRAY['lln', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Tends l''oreille : le carillon du Collège Albert Descamps, côté ouest de la Grand-Place, joue un air de « La P''tite Gayole », une chanson wallonne. Sur le bâtiment, « La Cité », sculpture en cuivre de 3 m de Philippe Denis, a été installée en 1980.'::text, ST_SetSRID(ST_MakePoint(4.61154, 50.66944), 4326), ARRAY['lln', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Les auditoires Agora (1977) sont le plus vieux bâtiment de la Grand-Place : neuf auditoires derrière ce béton brutaliste. La fresque « C''est la vie » de Claude Rahir date de 1977 et a été en partie complétée en 1995.'::text, ST_SetSRID(ST_MakePoint(4.61243, 50.66906), 4326), ARRAY['lln', 'streetart', 'uclouvain']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce « vaste navire de verre amarré au lac » (La Libre, 2001), c''est l''Aula Magna de Philippe Samyn, inaugurée le 2 mai 2001 : environ 30 m de haut, 70 m de long et la plus grande scène de Wallonie. En 2018, Emmanuel Macron et Charles Michel y ont débattu d''Europe avec des étudiants.'::text, ST_SetSRID(ST_MakePoint(4.61018, 50.66869), 4326), ARRAY['lln', 'architecture']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce lac de 5 ha n''est pas qu''un décor : aménagé en 1984, c''est un bassin d''orage qui protège la ville basse et la vallée des inondations. Le sentier de 1 570 m qui en fait le tour s''appelle « Rêverie du promeneur solitaire », d''après un tableau de Magritte. Baignade interdite !'::text, ST_SetSRID(ST_MakePoint(4.60827, 50.66763), 4326), ARRAY['lln', 'lac', 'nature']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Vidé en 2009 à cause de la pollution, le lac est resté à sec près d''un an. Au fond : des vélos, des motos, des boîtiers de DVD, un coffre-fort… et un revolver. Depuis, plus de plantes filtrantes et seulement des poissons indigènes. Cygnes, foulques et grèbes huppés te remercient de garder tes affaires.'::text, ST_SetSRID(ST_MakePoint(4.60438, 50.66468), 4326), ARRAY['lln', 'lac', 'biodiversite']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Tu es sur la plus vieille place de la ville. André Jacqmain et l''Atelier de Genval l''ont dessinée au début des années 1970, en béton brut qui garde l''empreinte des planches de coffrage. Le creux central ? 700 m² de chêne indigène, en partie venu du domaine royal de Ciergnon.'::text, ST_SetSRID(ST_MakePoint(4.61951, 50.66825), 4326), ARRAY['lln', 'brutalisme']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('This brutalist block was André Jacqmain''s science library (1970-1975). Since November 2017 it has been Musée L, the UCLouvain museum: about 32,000 objects in store, 800+ on display. In June 2025 it became the first modern building of Louvain-la-Neuve to be listed as protected heritage.'::text, ST_SetSRID(ST_MakePoint(4.62012, 50.66824), 4326), ARRAY['lln', 'museel', 'erasmus']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Repère les pochoirs de l''artiste Jaune sur le mur du restaurant universitaire : réalisés en juillet 2021 pour Fresh Paint OLLN, ils montrent des ouvriers communaux face à un monstre rose géant. Le bâtiment lui-même, d''André Jacqmain (1972), est classé monument.'::text, ST_SetSRID(ST_MakePoint(4.61887, 50.66818), 4326), ARRAY['lln', 'streetart']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Les Halles ont d''abord été proposées à Louis Kahn, qui a décliné et recommandé Yves Lepère. Avec Joseph Polet, il signe ce mélange de béton brut et de briques, inauguré le 23 septembre 1976. Budget oblige, la façade avant a perdu un étage : 4 niveaux devant, 5 derrière. Le rectorat est au 5e.'::text, ST_SetSRID(ST_MakePoint(4.61593, 50.66968), 4326), ARRAY['lln', 'uclouvain', 'architecture']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Deze Halles danken hun naam aan de Lakenhal in Leuven, het oudste gebouw dat de universiteit daar gebruikte. Binnen bewaart de UCLouvain de eerste steen van Louvain-la-Neuve, op 2 februari 1971 gelegd door koning Boudewijn. Leuven en LLN: sinds 1968 gescheiden, maar nog altijd familie.'::text, ST_SetSRID(ST_MakePoint(4.61593, 50.66972), 4326), ARRAY['lln', 'leuven', 'geschiedenis']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Lève les yeux : « Qu''est-ce qu''un intellectuel ? », fresque de 410 m² et 21 m de haut sur les Halles, réalisée en 1987 par le Collectif d''art public d''après un projet de Roger Somville. Une phrase sur le mur latéral en propose une lecture. Bonne question à méditer avant un examen.'::text, ST_SetSRID(ST_MakePoint(4.61599, 50.66968), 4326), ARRAY['lln', 'artpublic']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Wist je dat deze straat een knipoog naar Leuven is? De rue des Wallons verwijst naar de Leuvense Vlamingenstraat. Na "Walen buiten" en de splitsing van de universiteit in 1968 trok de Franstalige afdeling naar hier, en dit was een van de eerste grote assen van de nieuwe stad.'::text, ST_SetSRID(ST_MakePoint(4.61554, 50.66954), 4326), ARRAY['lln', 'leuven', '1968']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Eind jaren 1970 "ontvoerden" Franstalige studenten Fonske, het Leuvense standbeeld. Na meer dan een maand vond de politie hem hier, op de place des Wallons, met een bordje: "Fonske est en blocus". In 2018 schonk een Leuvense delegatie de stad een beeldje. Vrede gesloten!'::text, ST_SetSRID(ST_MakePoint(4.61698, 50.6685), 4326), ARRAY['lln', 'leuven', 'fonske']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Inaugurée en 1978, la chapelle de la Source est le tout premier lieu de culte de Louvain-la-Neuve, à deux pas de la place des Wallons, l''ancien cœur de la ville.'::text, ST_SetSRID(ST_MakePoint(4.6172, 50.6682), 4326), ARRAY['lln', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Louvain-la-Neuve station opened in October 1975 right under the city: ticket offices and stairs to the platforms are inside the Halles universitaires. Down on the platforms, most murals come from the 2015 Kosmopolite Art Tour: Mart Aire painted the parapet, Kool Koor and Popay decorated the lifts.'::text, ST_SetSRID(ST_MakePoint(4.61639, 50.66998), 4326), ARRAY['lln', 'erasmus', 'streetart']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Place Sainte-Barbe, c''est le berceau des ingénieurs : sainte Barbe est leur patronne. Les auditoires de Pierre Coulon et André Noterman comptent 35 salles et ont été les premiers inaugurés à LLN, en 1972. Les pavés blancs « Blanc de Bierges » ont été conçus pour la ville.'::text, ST_SetSRID(ST_MakePoint(4.62191, 50.66828), 4326), ARRAY['lln', 'epl', 'uclouvain']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Premier bâtiment achevé à Louvain-la-Neuve, le Cyclotron abritait à sa construction le plus grand cyclotron d''Europe. Les murs du bunker font 3 m d''épaisseur. Un cyclotron mis au point ici au milieu des années 1970 a donné naissance à une spin-off de l''université.'::text, ST_SetSRID(ST_MakePoint(4.62366, 50.66545), 4326), ARRAY['lln', 'sciences']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Cette ferme brabançonne remonte au XIIe siècle et a appartenu plus de six siècles à l''abbaye de Florival. Ernest Solvay l''achète en 1893, l''université en 1969. Aujourd''hui, c''est la « maison de toutes les musiques », avec une salle de concert dans la grange.'::text, ST_SetSRID(ST_MakePoint(4.6175, 50.66611), 4326), ARRAY['lln', 'patrimoine', 'musique']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le Parc de la Source a été réaménagé en 2010 : ses chemins en copeaux forment un parcours de santé. La promenade de la Nuit de Mai le relie au bois de Lauzelle. Cherche aussi, tout près, les Quatre Saisons d''Alfred Blondel, quatre figures féminines.'::text, ST_SetSRID(ST_MakePoint(4.61242, 50.67226), 4326), ARRAY['lln', 'nature']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le bois de Lauzelle est un site classé et une zone Natura 2000. L''université le gère pour produire du bois, accueillir le public et favoriser la biodiversité, sans abattre plus que ce qui pousse chaque année. Environ 35 à 50 chevreuils y vivent, et des castors s''y sont installés.'::text, ST_SetSRID(ST_MakePoint(4.61427, 50.68144), 4326), ARRAY['lln', 'lauzelle', 'nature']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Balade n°4 de l''office du tourisme : le ruisseau du Petit Ry affiche un indice biotique de 10/10, des mares accueillent salamandres et tritons alpestres, et une grotte à chauves-souris a été aménagée en 1996 près de la fontaine Paulus. Reste sur les sentiers, les fourmilières sont fragiles.'::text, ST_SetSRID(ST_MakePoint(4.61427, 50.68148), 4326), ARRAY['lln', 'lauzelle', 'balade']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Entre dans le hall du Collège Érasme (Jean Cosse et Émile Verhaegen, 1979) : en février-mars 2024, une équipe de la faculté y a peint une fresque « à la romaine », avec les techniques du troisième style de Pompéi et d''Oplontis. C''est aussi ici qu''a ouvert le premier musée de LLN, le 22 novembre 1979.'::text, ST_SetSRID(ST_MakePoint(4.61007, 50.66997), 4326), ARRAY['lln', 'uclouvain', 'fial']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Place Cardinal Mercier, la « Fleur de la liberté » de Jacques Moeschal (1989) s''élève à 3,80 m. La place a été pavée et refermée par deux nouveaux collèges entre 1996 et 1999. Juste à côté, rue Cardinal Mercier, la fontaine aux masques de Jean Willame t''attend.'::text, ST_SetSRID(ST_MakePoint(4.61066, 50.67018), 4326), ARRAY['lln', 'artpublic']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : quelle tour mythique se dresse au fond de cette fresque ? Réponse : la tour de Babel, symbole du savoir et de la diversité. « La Tour infinie » (13 m sur 7 m) a été dessinée par François Schuiten et peinte par Alexandre Obolensky, dévoilée en avril 2010.'::text, ST_SetSRID(ST_MakePoint(4.61116, 50.66907), 4326), ARRAY['lln', 'fresque', 'bd']::text[], 'mystery'::text, NULL::timestamptz, 'Une tour qui ne s''arrête jamais.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : quel prénom est gravé sous ce buste d''homme en costume-cravate ? Réponse : Jozef. La plaque « Pour Jozef » est datée du 4-12-1979 : les étudiants voulaient honorer les « petits » de l''université, lassés d''entendre parler seulement des grands noms.'::text, ST_SetSRID(ST_MakePoint(4.62176, 50.66836), 4326), ARRAY['lln', 'epl', 'folklore']::text[], 'mystery'::text, NULL::timestamptz, 'Un buste pas comme les autres.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Il y a 56 ans jour pour jour, le 2 février 1971, le roi Baudouin posait ici, au Cyclotron, la première pierre de l''université à Louvain-la-Neuve. Vingt mois plus tard, le 20 octobre 1972, s''ouvrait la première année académique sur place. Joyeux anniversaire, LLN !'::text, ST_SetSRID(ST_MakePoint(4.62366, 50.66549), 4326), ARRAY['lln', 'anniversaire', 'uclouvain']::text[], 'capsule'::text, '2027-02-02T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Il y a 55 ans jour pour jour, le 20 octobre 1972, s''ouvrait ici la première année académique à Louvain-la-Neuve, au milieu des chantiers. Les pionniers ? Des ingénieurs de 4e et 5e année, des physiciens et leurs doctorants. Pense à eux en traversant la place.'::text, ST_SetSRID(ST_MakePoint(4.62146, 50.66825), 4326), ARRAY['lln', 'anniversaire', 'epl']::text[], 'capsule'::text, '2027-10-20T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Il y a 10 ans jour pour jour, le 18 novembre 2017, le Musée L ouvrait ses portes au public dans l''ancienne bibliothèque des sciences d''André Jacqmain. Depuis juin 2025, le bâtiment est classé. Bon anniversaire au musée de l''UCLouvain !'::text, ST_SetSRID(ST_MakePoint(4.62012, 50.66828), 4326), ARRAY['lln', 'museel', 'anniversaire']::text[], 'capsule'::text, '2027-11-18T00:00:00+01:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Il y a 42 ans jour pour jour, le 21 mai 1985, Jean-Paul II s''adressait ici à quelque 30 000 personnes lors de sa première visite en Belgique. En souvenir, le pont où son hélicoptère s''est posé porte depuis le nom de « Pont du Pape ».'::text, ST_SetSRID(ST_MakePoint(4.6116, 50.6694), 4326), ARRAY['lln', 'histoire']::text[], 'capsule'::text, '2027-05-21T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : que tient le savant de bronze entre ses doigts, face à son tableau de cuivre ? Réponse : un morceau de craie. Ce monument de Gigi Warny honore Georges Lemaître (1894-1966), « père de la théorie du Big Bang », comme le rappelle son socle.'::text, ST_SetSRID(ST_MakePoint(4.61944, 50.66839), 4326), ARRAY['lln', 'science', 'patrimoine']::text[], 'mystery'::text, NULL::timestamptz, 'Un prêtre devant un tableau. Ce qu''il y a écrit a changé l''histoire de l''Univers.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : quelle lettre de l''alphabet peut-on voir dans les piliers en équerre de ce bâtiment de béton ? Réponse : un L. Ancienne bibliothèque des sciences d''André Jacqmain (1970-1975), devenue le Musée L en 2017 : le nom évoque Louvain, et on y voit un L.'::text, ST_SetSRID(ST_MakePoint(4.62012, 50.6682), 4326), ARRAY['lln', 'architecture', 'musee']::text[], 'mystery'::text, NULL::timestamptz, 'Le béton de ce bâtiment cache une signature. Regarde les piliers de plus près.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : autour de quel objet les deux étudiants de bronze sont-ils accroupis ? Réponse : un livre ouvert. Léon et Valérie, sculptés par Gigi Warny, sont installés place de l''Université depuis 1984.'::text, ST_SetSRID(ST_MakePoint(4.61506, 50.66977), 4326), ARRAY['lln', 'sculpture', 'etudiants']::text[], 'mystery'::text, NULL::timestamptz, 'Deux étudiants n''ont jamais quitté la place. Ils révisent depuis des décennies.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : que tend cette main de bronze aux passants, depuis la façade de brique des Halles ? Réponse : un diplôme. Œuvre de Gigi Warny (1995) : la tradition veut que les étudiants la touchent avant leurs examens pour se porter chance.'::text, ST_SetSRID(ST_MakePoint(4.6152, 50.66974), 4326), ARRAY['lln', 'sculpture', 'etudiants']::text[], 'mystery'::text, NULL::timestamptz, 'Les étudiants la frôlent avant chaque session. Trouve-la et fais comme eux.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : combien d''échancrures s''ouvrent au sommet du clocher pour recevoir les cloches ? Réponse : quatre. Église Saint-François d''Assise (Jean Cosse) : un clocher de 30 m inspiré des campaniles italiens, « quatre mains tendues vers le ciel », bénie par Jean-Paul II en 1985.'::text, ST_SetSRID(ST_MakePoint(4.60928, 50.66956), 4326), ARRAY['lln', 'patrimoine', 'architecture']::text[], 'mystery'::text, NULL::timestamptz, 'Un campanile de brique au cœur de la ville nouvelle. Lève les yeux et compte.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));

-- namur.csv
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Sous tes pieds, la citadelle est truffée de galeries : Napoléon l''a surnommée « la termitière de l''Europe ». Environ 500 m de souterrains restaurés se visitent aujourd''hui avec un guide. Le site est classé patrimoine exceptionnel de Wallonie.'::text, ST_SetSRID(ST_MakePoint(4.86265, 50.45935), 4326), ARRAY['namur', 'citadelle']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Tot 1891 was deze citadel een echte militaire vesting; daarna nam een nieuwe ring van forten die rol over. Toch bleef het leger hier tot 1977. In de jaren 1930 kreeg de commandopost van de Versterkte Stelling Namen hier een beschermde plek. Vandaag is de citadel vrij toegankelijk.'::text, ST_SetSRID(ST_MakePoint(4.86389, 50.46056), 4326), ARRAY['namur', 'citadelle']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Il y a 335 ans jour pour jour, le 30 juin 1692, la citadelle capitulait face à l''armée de Louis XIV, après un siège mené par Vauban. En face, Menno van Coehoorn, qui a conçu la forme actuelle de la forteresse, avait défendu le Fort William jusqu''au 22 juin.'::text, ST_SetSRID(ST_MakePoint(4.86091, 50.45907), 4326), ARRAY['namur', 'citadelle', 'histoire']::text[], 'capsule'::text, '2027-06-30T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Namur avait déjà un téléphérique : de 1956 à 1997, ses cabines en forme d''œuf montaient côté Meuse. Il a fermé à cause d''un rocher de 53 tonnes menaçant de tomber, de cabines plus aux normes et d''un incendie criminel à la gare du bas. Le nouveau, inauguré en mai 2021, longe le versant Sambre.'::text, ST_SetSRID(ST_MakePoint(4.85872, 50.45778), 4326), ARRAY['namur', 'telepherique']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('This cable car opened in May 2021: 652 m of cable and 102 m of climb, about four minutes from Place Maurice Servais up to the Citadel. Six cabins, six seats each. Perfect when you''re late for sunset on the ramparts.'::text, ST_SetSRID(ST_MakePoint(4.86529, 50.46183), 4326), ARRAY['namur', 'cablecar']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Le Stade des Jeux, dessiné par George Hobé et inauguré en 1910, est l''un des premiers bâtiments civils belges construits en grande partie en béton armé. Classé depuis 2015, il fait l''objet, avec le théâtre de verdure voisin, d''une restauration lancée en 2024.'::text, ST_SetSRID(ST_MakePoint(4.85662, 50.45618), 4326), ARRAY['namur', 'citadelle', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Deze bronzen reuzenschildpad is ''Searching for Utopia'' van de in Antwerpen geboren kunstenaar Jan Fabre, zo''n 7 meter lang. Ze kwam in 2015 naar Namen voor de tentoonstelling ''Facing Time Rops/Fabre''. Daarna zorgden de stad, schenkers en inwoners er samen voor dat ze bleef. De ruiter tuurt naar de horizon.'::text, ST_SetSRID(ST_MakePoint(4.86678, 50.46103), 4326), ARRAY['namur', 'publiekekunst']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Dès les XIe-XIIe siècles, ce site abritait le premier hôpital de Namur, pour les malades, les pauvres et les pèlerins. L''hospice ferme en 1965, reste abandonné, puis accueille le Parlement de Wallonie en 1998. L''ancien dortoir des femmes est devenu la salle des séances plénières.'::text, ST_SetSRID(ST_MakePoint(4.86804, 50.46073), 4326), ARRAY['namur', 'grognon', 'wallonie']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Son surnom ? L''Élysette, le « petit Élysée ». Construite en 1877 par le maître-tanneur Xavier Thibault, cette maison est aujourd''hui le siège du gouvernement wallon et abrite le bureau du ministre-président.'::text, ST_SetSRID(ST_MakePoint(4.86906, 50.45918), 4326), ARRAY['namur', 'wallonie']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('L''Enjambée relie le Grognon à Jambes et a ouvert au public le 11 mai 2020. Avant ça, on l''a testée avec environ 150 tonnes de charge, l''équivalent de 2 000 personnes. Son nom se traduit en wallon namurois par « ascauchîye ».'::text, ST_SetSRID(ST_MakePoint(4.8701, 50.46055), 4326), ARRAY['namur', 'confluent', 'jambes']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : avant de traverser, regarde sous la passerelle : combien de piles touchent la Meuse ? Réponse : zéro ! L''Enjambée repose sur deux « béquilles » posées sur les chemins de halage, de part et d''autre de la Meuse : la travée centrale franchit 100 m d''un seul bond. Les bateaux passent sans obstacle. Rampes comprises, l''ouvrage mesure 184 m.'::text, ST_SetSRID(ST_MakePoint(4.8701, 50.46059), 4326), ARRAY['namur', 'confluent']::text[], 'mystery'::text, NULL::timestamptz, 'Avant de traverser, regarde sous la passerelle : combien de piles touchent la Meuse ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Fin du XVIe siècle, Namur construit ici sa halle aux viandes, pour mieux contrôler le commerce et l''hygiène. Au XVIIe siècle, l''étage sert de théâtre pendant des décennies. Les fouilles ont même retrouvé des latrines suspendues au-dessus de la Sambre. Glamour.'::text, ST_SetSRID(ST_MakePoint(4.86809, 50.46218), 4326), ARRAY['namur', 'grognon', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Cette tour date de 1388 : c''était la tour Saint-Jacques de l''enceinte. Elle n''est devenue beffroi qu''après la destruction, lors du siège de 1745, de la collégiale Saint-Pierre-au-Château qui abritait la cloche de la ville. Inscrite au patrimoine mondial de l''UNESCO en 1999.'::text, ST_SetSRID(ST_MakePoint(4.86708, 50.46383), 4326), ARRAY['namur', 'beffroi', 'unesco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce mémorial rappelle le bombardement américain du 18 août 1944. À quelques pas, la tour Marie Spilar, vestige de l''enceinte médiévale, a été touchée ce jour-là ; restaurée en 1949, son dégagement a donné son nom à la rue de la Tour.'::text, ST_SetSRID(ST_MakePoint(4.86707, 50.46369), 4326), ARRAY['namur', 'histoire']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : cette tour médiévale surveillait l''enceinte. Compte les meurtrières de son rez-de-chaussée. Réponse : trois ! Deux d''entre elles couvraient les murs de l''enceinte. La tour, semi-circulaire et en calcaire de Meuse, doit son nom à une certaine Marie Spilar : elle a été bâtie derrière sa propriété.'::text, ST_SetSRID(ST_MakePoint(4.86841, 50.46338), 4326), ARRAY['namur', 'patrimoine']::text[], 'mystery'::text, NULL::timestamptz, 'Cette tour médiévale surveillait l''enceinte. Compte les meurtrières de son rez-de-chaussée.'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : deux Namurois en bronze se disputent quelque chose de très lent. Quoi ? Réponse : des escargots ! Djoseph et Françwès, personnages du dessinateur Jean Legrand, jouent avec humour sur la réputation de lenteur des Namurois. Installés ici en 2000, ils se chamaillent autour de deux escargots : l''un tenu en laisse, l''autre dans une cage.'::text, ST_SetSRID(ST_MakePoint(4.86722, 50.46344), 4326), ARRAY['namur', 'art']::text[], 'mystery'::text, NULL::timestamptz, 'Deux Namurois en bronze se disputent quelque chose de très lent. Quoi ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce théâtre à l''italienne a été reconstruit en 1863 après un incendie, en grès, une pierre rare à Namur. Entièrement rénové en 1998. Si tu entres dans le foyer, lève les yeux : la fresque « Théâtre » de Garouste orne le plafond depuis le 16 décembre 1999.'::text, ST_SetSRID(ST_MakePoint(4.86816, 50.46437), 4326), ARRAY['namur', 'theatre']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('La place du Marché aux Légumes existe depuis 1781. Plus de marché aujourd''hui, mais c''est un des grands points de rendez-vous des Namurois. L''église Saint-Jean-Baptiste qui la borde remonte au XIIIe siècle et a été restaurée en 1547, 1616 et 1890.'::text, ST_SetSRID(ST_MakePoint(4.86499, 50.46326), 4326), ARRAY['namur', 'patrimoine']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Baroque overload: Saint-Loup was built for the Jesuits from 1621 to 1645, its vaults carved in Maastricht tuffeau. Baudelaire visited it with Félicien Rops in March 1866 and collapsed in Namur, a stroke that led to his death. He called it a ''merveille sinistre et galante''.'::text, ST_SetSRID(ST_MakePoint(4.86328, 50.464), 4326), ARRAY['namur', 'baroque']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : sur ce mur, un enfant ouvre un livre. Qu''est-ce qui en sort ? Réponse : deux échasseurs en plein combat ! « Vive Nameur po tot », signée Kahef, emprunte son titre à une chanson populaire des Fêtes de Wallonie. L''idée : le patrimoine namurois transmis aux générations suivantes.'::text, ST_SetSRID(ST_MakePoint(4.86251, 50.46453), 4326), ARRAY['namur', 'streetart']::text[], 'mystery'::text, NULL::timestamptz, 'Sur ce mur, un enfant ouvre un livre. Qu''est-ce qui en sort ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Joyeux anniversaire, Félicien ! Rops est né à Namur le 7 juillet 1833. Graveur et illustrateur, ami de Baudelaire, il a signé le frontispice des « Épaves » en 1866. Le musée qui lui est consacré, ici rue Fumal, conserve environ 3 000 gravures et 500 dessins et peintures.'::text, ST_SetSRID(ST_MakePoint(4.86259, 50.46301), 4326), ARRAY['namur', 'rops']::text[], 'capsule'::text, '2027-07-07T00:00:00+02:00'::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Saint-Aubain est devenue cathédrale en 1559, puis a été rebâtie de 1751 à 1767 sur les plans de l''architecte tessinois Gaetano Matteo Pisoni. Elle garde un secret royal : derrière une plaque de marbre près du maître-autel repose le cœur de Don Juan d''Autriche, mort en 1578. Son corps est à l''Escorial.'::text, ST_SetSRID(ST_MakePoint(4.86003, 50.46452), 4326), ARRAY['namur', 'cathedrale']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : regarde la cathédrale de l''extérieur : un élément n''a pas le même âge que le reste. Lequel ? Réponse : le clocher ! La tour est médiévale : c''est le principal vestige de l''église d''avant la grande reconstruction de 1751-1767. Le reste du bâtiment est du XVIIIe siècle, d''où ce contraste de styles.'::text, ST_SetSRID(ST_MakePoint(4.86003, 50.46456), 4326), ARRAY['namur', 'cathedrale']::text[], 'mystery'::text, NULL::timestamptz, 'Regarde la cathédrale de l''extérieur : un élément n''a pas le même âge que le reste. Lequel ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('En 1831, les jésuites ouvrent ici leurs facultés avec 2 étudiants et une seule matière : la philosophie. Aujourd''hui, l''UNamur compte plus de 7 000 étudiants de 63 nationalités. Pas mal pour une fac qui a commencé plus petite qu''un TP du lundi matin.'::text, ST_SetSRID(ST_MakePoint(4.86014, 50.46593), 4326), ARRAY['unamur', 'namur']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Ce long bâtiment a été construit en sept mois, en 1692-1693, sous la direction de Vauban, l''ingénieur de Louis XIV, comme entrepôt de vivres et de fourrage. L''université l''a racheté en 1977 et l''architecte Roger Bastin l''a restauré. Les guerres de Louis XIV, version campus.'::text, ST_SetSRID(ST_MakePoint(4.85742, 50.4642), 4326), ARRAY['unamur', 'namur', 'vauban']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Cette fresque en trompe-l''œil, créée en 2004 par CitéCréation, est un grand livre ouvert sur l''histoire de Namur, de la Wallonie et de la Belgique. Aux fenêtres : Blanche de Namur, Dominique Pire, Ernest Solvay, François Bovesse et Georges Simenon. L''athlète Nafissatou Thiam a été ajoutée plus tard.'::text, ST_SetSRID(ST_MakePoint(4.86623, 50.46626), 4326), ARRAY['namur', 'streetart']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : à gauche de la grande fresque, des habitants minuscules t''observent depuis les murs. Qui sont-ils ? Réponse : des mini-sculptures de l''artiste Isaac Cordal, cachées sur les murs de l''Hôtel de Ville. Le plan « L''art dans la ville » de Namur en recense une quarantaine : ouvre l''œil ailleurs aussi.'::text, ST_SetSRID(ST_MakePoint(4.86623, 50.4663), 4326), ARRAY['namur', 'streetart']::text[], 'mystery'::text, NULL::timestamptz, 'À gauche de la grande fresque, des habitants minuscules t''observent depuis les murs. Qui sont-ils ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : sous le pont de Louvain, un enfant tire un chat. Mais le chat regarde ailleurs : quoi ? Réponse : un petit rongeur ! Cette fresque de près de 60 m du duo Telmo & Miel, basé aux Pays-Bas, revisite le jeu du chat et de la souris. Ces muralistes adorent jouer avec les points de vue et les transparences superposées.'::text, ST_SetSRID(ST_MakePoint(4.86748, 50.471), 4326), ARRAY['namur', 'streetart']::text[], 'mystery'::text, NULL::timestamptz, 'Sous le pont de Louvain, un enfant tire un chat. Mais le chat regarde ailleurs : quoi ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Dit bronzen beeld eert de steltlopers van Namen en staat op de plek van de vroegere Porte des Ardennes. Al op 8 december 1411 verbood de graaf van Namen steltgevechten voor wie ouder was dan 13: het oudste document over de traditie. Sinds 2021 staat ze op de UNESCO-lijst van immaterieel erfgoed.'::text, ST_SetSRID(ST_MakePoint(4.87388, 50.46363), 4326), ARRAY['namur', 'echasseurs', 'unesco']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Énigme : près du pont des Ardennes, un cheval saute la Meuse. Combien de cavaliers porte-t-il ? Réponse : quatre : les quatre fils Aymon, en lutte contre Charlemagne, sur le cheval Bayard de la légende. La sculpture d''Olivier Strebelle a été créée pour l''Expo 58 à Bruxelles et est arrivée à Namur le 14 décembre 1961.'::text, ST_SetSRID(ST_MakePoint(4.87384, 50.46326), 4326), ARRAY['namur', 'art']::text[], 'mystery'::text, NULL::timestamptz, 'Près du pont des Ardennes, un cheval saute la Meuse. Combien de cavaliers porte-t-il ?'::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('De Pont des Ardennes werd op 3 juli 1954 ingehuldigd: één overspanning van 138 meter, zonder pijlers in de Maas, zodat schepen vrij passeren. Er gingen zo''n 400.000 klinknagels in. Bij de belastingproef reden er 24 tanks van 42 ton op. Hij hield stand.'::text, ST_SetSRID(ST_MakePoint(4.87494, 50.46267), 4326), ARRAY['namur', 'jambes']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('« Simplifiez, simplifiez encore, simplifiez toujours » : cette fresque de Démosthène Stellas (collectif Drash) part de ce principe de l''architecte Alphonse Balat. Elle glisse de formes réalistes vers des motifs suggérés, inspirés de l''Art nouveau, dans des verts qui évoquent la Meuse.'::text, ST_SetSRID(ST_MakePoint(4.87085, 50.45992), 4326), ARRAY['jambes', 'streetart']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES ('Cette fresque courbe d''environ 10 m sur 5, signée du collectif bruxellois Farm Prod, rend hommage à la Frairie des Masuis et Cotelis jambois, groupe de danse traditionnelle fondé en 1960 pour faire revivre les traditions de Jambes. Cherche le pont entre Namur et Jambes dans la composition.'::text, ST_SetSRID(ST_MakePoint(4.87232, 50.45361), 4326), ARRAY['jambes', 'folklore']::text[], 'standard'::text, NULL::timestamptz, NULL::text))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
