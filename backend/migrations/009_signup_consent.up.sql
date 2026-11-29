-- 009 : preuve du consentement a l'inscription (RGPD, ticket #4).
-- Colonnes vides pour les comptes existants (crees avant cette regle).
ALTER TABLE users ADD COLUMN IF NOT EXISTS terms_accepted_at TIMESTAMPTZ;
ALTER TABLE users ADD COLUMN IF NOT EXISTS terms_version TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS age_confirmed_at TIMESTAMPTZ;
