-- =============================================================
-- Migration 018 : acceptation des « Règles de GeoNote » (ticket #88).
-- Additive : deux colonnes vides, aucune donnée existante touchée.
--
-- Les stores (Apple 1.2, Google Play) demandent que les règles de la
-- communauté soient acceptées avant de publier. L'appli les montre une fois,
-- avant la première note ou le premier commentaire ; l'API refuse de publier
-- tant que la version en cours (model.RulesVersion) n'est pas acceptée.
-- Comme terms_version (migration 009) : la date et la version acceptées,
-- pour pouvoir redemander l'accord quand les règles changent.
-- =============================================================

ALTER TABLE users ADD COLUMN IF NOT EXISTS rules_accepted_at TIMESTAMPTZ;
ALTER TABLE users ADD COLUMN IF NOT EXISTS rules_version TEXT;
