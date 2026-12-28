package service

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// RetentionJob est la voie de secours du workflow purge-expired-prod
// (ticket #4) : l'API de production efface elle-meme, au plus une fois par
// 24 h toutes instances confondues, les messages expires depuis plus de
// 30 jours. Meme fonction et memes garde-fous que cmd/purgeexpired
// (repository.PurgeExpiredMessages : jamais sous 30 jours, lots de 500).
//
// Elle tourne a part des requetes : dans une goroutine, avec sa propre
// connexion (un pool d'une connexion ouvert seulement quand le passage est
// du), si bien qu'elle ne prend jamais une connexion du pool de l'API
// pendant l'effacement et qu'une erreur ne touche aucune requete.
// La trace (date, nombre de messages, code d'erreur) est dans la table
// maintenance_runs et dans le journal, sans aucune donnee personnelle.
type RetentionJob struct {
	claim  func(ctx context.Context) (bool, error)
	purge  func(ctx context.Context) (int64, bool, error)
	finish func(ctx context.Context, n int64, errCode string) error
	logf   func(format string, args ...any)

	// Every : intervalle minimal entre deux passages (24 h).
	Every time.Duration
	// Check : frequence a laquelle chaque instance regarde si le passage est du.
	Check time.Duration
	// FirstDelay : attente apres le demarrage (ne pas peser sur le demarrage a froid).
	FirstDelay time.Duration
	// Timeout : duree maximale d'un passage.
	Timeout time.Duration
}

const (
	retentionBatch      = 500
	retentionMaxBatches = 200
)

// NewRetentionJob relie la tache a la base. poolCfg est la configuration du
// pool de l'API ; une copie limitee a une connexion sert a l'effacement.
func NewRetentionJob(pool *pgxpool.Pool, poolCfg *pgxpool.Config, logf func(string, ...any)) *RetentionJob {
	j := &RetentionJob{
		logf:       logf,
		Every:      24 * time.Hour,
		Check:      time.Hour,
		FirstDelay: 20 * time.Second,
		Timeout:    3 * time.Minute,
	}
	j.claim = func(ctx context.Context) (bool, error) {
		return repository.ClaimRun(ctx, pool, repository.PurgeRunName, j.Every)
	}
	j.finish = func(ctx context.Context, n int64, errCode string) error {
		return repository.FinishRun(ctx, pool, repository.PurgeRunName, j.Every, n, errCode)
	}
	j.purge = func(ctx context.Context) (int64, bool, error) {
		cfg := poolCfg.Copy()
		cfg.MaxConns = 1
		cfg.MinConns = 0
		own, err := pgxpool.NewWithConfig(ctx, cfg)
		if err != nil {
			return 0, false, err
		}
		defer own.Close()
		return repository.PurgeExpiredMessages(ctx, own, repository.MinRetentionDays, retentionBatch, retentionMaxBatches)
	}
	return j
}

// Start lance la tache en fond jusqu'a l'annulation de ctx. Le canal
// renvoye se ferme quand la goroutine est finie (attendre a l'arret pour
// que la fin du passage soit notee avant la fermeture du pool).
func (j *RetentionJob) Start(ctx context.Context) <-chan struct{} {
	done := make(chan struct{})
	go func() {
		defer close(done)
		timer := time.NewTimer(j.FirstDelay)
		defer timer.Stop()
		for {
			select {
			case <-ctx.Done():
				return
			case <-timer.C:
			}
			if ctx.Err() != nil {
				return
			}
			j.RunOnce(ctx)
			timer.Reset(j.Check)
		}
	}()
	return done
}

// RunOnce fait un passage s'il est du. Elle ne panique jamais et ne renvoie
// rien : tout est journalise (nombres et codes seulement).
func (j *RetentionJob) RunOnce(parent context.Context) {
	defer func() {
		if r := recover(); r != nil {
			j.logf("[retention] passage interrompu (panique %T)", r)
		}
	}()

	claimCtx, cancel := context.WithTimeout(parent, 10*time.Second)
	claimed, err := j.claim(claimCtx)
	cancel()
	if err != nil {
		// Table absente (migration 017 pas encore appliquee), base
		// injoignable... : on reessaie a la prochaine verification.
		j.logf("[retention] passage non reserve : %v", repository.PublicError(err))
		return
	}
	if !claimed {
		return
	}

	runCtx, cancel := context.WithTimeout(parent, j.Timeout)
	n, more, err := j.purge(runCtx)
	cancel()
	code := repository.ErrorCode(err)

	// Contexte a part : noter la fin meme si le passage a depasse son delai.
	finCtx, cancel := context.WithTimeout(context.WithoutCancel(parent), 10*time.Second)
	if ferr := j.finish(finCtx, n, code); ferr != nil {
		j.logf("[retention] fin du passage non notee : %v", repository.PublicError(ferr))
	}
	cancel()

	switch {
	case err != nil:
		j.logf("[retention] %d message(s) efface(s), puis echec : %v (nouvel essai dans 1 h environ)", n, repository.PublicError(err))
	default:
		msg := fmt.Sprintf("[retention] %d message(s) expire(s) depuis plus de %d jours efface(s)", n, repository.MinRetentionDays)
		if more {
			msg += " ; limite du passage atteinte, la suite au passage suivant"
		}
		j.logf("%s", msg)
	}
}
