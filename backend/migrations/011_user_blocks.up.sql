-- =============================================================
-- Migration 011: bloquer un utilisateur (ticket #5)
-- Exige par Apple et Google pour les reseaux sociaux.
-- Ajoute seulement une table : aucune donnee existante n'est touchee.
--
-- Une ligne (blocker_id, blocked_id) = blocker_id a bloque blocked_id.
-- Le masquage est dans les deux sens : aucun des deux ne voit plus les
-- notes ni les commentaires de l'autre (carte, fil, profil, commentaires).
-- Les deux cles sont en ON DELETE CASCADE (regle de CLAUDE.md :
-- la suppression de compte en depend).
-- =============================================================

CREATE TABLE IF NOT EXISTS user_blocks (
    blocker_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_id, blocked_id),
    CONSTRAINT user_blocks_not_self CHECK (blocker_id <> blocked_id)
);

-- La cle primaire sert « qui ai-je bloque ? » ; cet index sert
-- « qui m'a bloque ? » (masquage dans l'autre sens).
CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked ON user_blocks(blocked_id, blocker_id);
