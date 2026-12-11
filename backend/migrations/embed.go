// Package migrations embarque les fichiers SQL dans le binaire de l'API :
// au demarrage en mode deploye, internal/dbmigrate applique ceux qui
// manquent (voie de secours de scripts/migrate.sh, docs/migrations.md).
//
// Docker (docker-entrypoint-initdb.d) ignore ce fichier : il ne lit que les
// .sql et .sh.
package migrations

import "embed"

// Files contient les migrations NNN_sujet.up.sql (pas les .down.sql).
//
//go:embed *.up.sql
var Files embed.FS
