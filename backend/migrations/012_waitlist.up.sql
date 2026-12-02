-- 012 : liste d'attente du site public (ticket #8).
-- Additive : beta_signups (001) sert de liste d'attente ; on ajoute la ville,
-- la langue du formulaire et la preuve du consentement (RGPD).
-- Colonnes vides pour les lignes existantes (inscrites avant cette regle).
-- La table n'est liee a aucun compte : la suppression de compte l'efface par
-- adresse e-mail (repository.UserRepo.Delete).
ALTER TABLE beta_signups ADD COLUMN IF NOT EXISTS city TEXT;
ALTER TABLE beta_signups ADD COLUMN IF NOT EXISTS locale TEXT;
ALTER TABLE beta_signups ADD COLUMN IF NOT EXISTS consent_at TIMESTAMPTZ;
ALTER TABLE beta_signups ADD COLUMN IF NOT EXISTS consent_version TEXT;
-- La suppression de compte cherche l'adresse sans tenir compte de la casse.
CREATE INDEX IF NOT EXISTS beta_signups_lower_email_idx ON beta_signups (lower(email));
