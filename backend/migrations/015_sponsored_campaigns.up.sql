-- =============================================================
-- Migration 015 : messages sponsorises, cote serveur (ticket #6).
-- Additive : 2 nouvelles tables et leurs index. Aucune donnee existante
-- n'est touchee ; le code deja deploye fonctionne avant comme apres.
--
-- Un annonceur (commerce) a des campagnes. Une campagne met en avant un
-- message deja present dans `messages` (publie par le compte du commerce ou
-- par le compte officiel), aupres des personnes qui se trouvent a moins de
-- `radius_meters` de ce message, entre `starts_at` et `ends_at`.
-- Seules les campagnes `active` sont montrees dans l'appli.
-- =============================================================

CREATE TABLE IF NOT EXISTS advertisers (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    -- Nom du commerce, affiche sous le message sponsorise.
    name          VARCHAR(100) NOT NULL,
    contact_email VARCHAR(255),
    contact_phone VARCHAR(50),
    -- Numero de TVA, facultatif.
    vat_number    VARCHAR(30),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT advertisers_name_not_blank CHECK (btrim(name) <> '')
);

CREATE TABLE IF NOT EXISTS sponsored_campaigns (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    advertiser_id UUID NOT NULL REFERENCES advertisers(id) ON DELETE CASCADE,
    -- Message mis en avant. ON DELETE CASCADE : si le message (ou le compte
    -- qui l'a publie) est supprime, la campagne disparait avec lui.
    message_id    UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    -- Zone de diffusion autour du message, en metres (20 km au plus : la
    -- recherche elargie ne va pas plus loin).
    radius_meters INTEGER NOT NULL DEFAULT 1000,
    starts_at     TIMESTAMPTZ NOT NULL,
    ends_at       TIMESTAMPTZ NOT NULL,
    -- draft = brouillon, pending_review = en attente de moderation,
    -- active = diffusee (entre starts_at et ends_at), ended = terminee.
    status        VARCHAR(20) NOT NULL DEFAULT 'draft',
    -- Montant convenu, en centimes d'euro (NULL = test gratuit).
    amount_cents  INTEGER,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT sponsored_campaigns_status_check
        CHECK (status IN ('draft', 'pending_review', 'active', 'ended')),
    CONSTRAINT sponsored_campaigns_radius_check
        CHECK (radius_meters BETWEEN 50 AND 20000),
    CONSTRAINT sponsored_campaigns_dates_check CHECK (ends_at > starts_at),
    CONSTRAINT sponsored_campaigns_amount_check
        CHECK (amount_cents IS NULL OR amount_cents >= 0)
);

-- L'API lit seulement les campagnes actives (peu nombreuses).
CREATE INDEX IF NOT EXISTS idx_sponsored_campaigns_active
    ON sponsored_campaigns (ends_at) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_sponsored_campaigns_advertiser
    ON sponsored_campaigns (advertiser_id);
CREATE INDEX IF NOT EXISTS idx_sponsored_campaigns_message
    ON sponsored_campaigns (message_id);
