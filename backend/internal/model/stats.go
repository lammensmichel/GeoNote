package model

// AdminStats : compteurs internes pour la revue du directeur (#34).
// Aucun chiffre commercial (annonceurs, campagnes, montants) ni donnee
// personnelle : seulement des totaux.
type AdminStats struct {
	// Inscrits : comptes, sans le compte officiel GeoNote.
	Inscrits int64 `json:"inscrits"`
	// Actifs7j : personnes (sans le compte officiel) qui ont publie une note,
	// un commentaire, un like, une reaction ou ouvert un mystere sur 7 jours.
	Actifs7j int64 `json:"actifs_7j"`
	// MessagesVisibles : notes en ligne maintenant (non masquees, non
	// expirees, capsules revelees), toutes visibilites (publique, amis,
	// privee), sans celles du compte officiel.
	MessagesVisibles int64 `json:"messages_visibles"`
	// Messages7j : notes publiees sur 7 jours (non masquees, toutes
	// visibilites), sans le compte officiel. Les notes expirent en 24 h : ce compteur suit le volume reel.
	Messages7j int64 `json:"messages_7j"`
	// MessagesOfficiels : notes du compte officiel encore en base.
	MessagesOfficiels int64 `json:"messages_officiels"`
	// ListeAttente : adresses sur la liste d'attente du site (#8).
	ListeAttente int64 `json:"liste_attente"`
}
