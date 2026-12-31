package repository

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/model"
)

type UserRepo struct {
	pool *pgxpool.Pool
}

func NewUserRepo(pool *pgxpool.Pool) *UserRepo {
	return &UserRepo{pool: pool}
}

func (r *UserRepo) Create(ctx context.Context, user *model.User) error {
	err := r.pool.QueryRow(ctx,
		`INSERT INTO users (username, email, password_hash, terms_accepted_at, terms_version, age_confirmed_at)
		 VALUES ($1, $2, $3, NOW(), $4, NOW())
		 RETURNING id, created_at`,
		user.Username, user.Email, user.PasswordHash, model.TermsVersion,
	).Scan(&user.ID, &user.CreatedAt)
	user.AuthProvider = "email" // column default
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23505" { // unique_violation
		return ErrUserExists
	}
	return err
}

func (r *UserRepo) GetByEmail(ctx context.Context, email string) (*model.User, error) {
	u := &model.User{}
	err := r.pool.QueryRow(ctx,
		`SELECT id, username, email, password_hash, avatar_url, is_anonymous, auth_provider, `+rulesAcceptedSQL+`, created_at, banned_at IS NOT NULL
		 FROM users WHERE email = $1`,
		email,
	).Scan(&u.ID, &u.Username, &u.Email, &u.PasswordHash, &u.AvatarURL, &u.IsAnonymous, &u.AuthProvider, &u.RulesAccepted, &u.CreatedAt, &u.Banned)
	if err != nil {
		return nil, err
	}
	return u, nil
}

func (r *UserRepo) GetByID(ctx context.Context, id string) (*model.User, error) {
	u := &model.User{}
	err := r.pool.QueryRow(ctx,
		`SELECT `+userColumns+` FROM users WHERE id = $1`,
		id,
	).Scan(&u.ID, &u.Username, &u.Email, &u.AvatarURL, &u.IsAnonymous, &u.AuthProvider, &u.RulesAccepted, &u.CreatedAt, &u.Banned)
	if err != nil {
		return nil, err
	}
	return u, nil
}

// AcceptRules records that the user accepted the current « Règles de
// GeoNote » (#88). Idempotent: accepting the same version again keeps the
// first date. Returns ErrNotFound if the user does not exist.
func (r *UserRepo) AcceptRules(ctx context.Context, id string) error {
	tag, err := r.pool.Exec(ctx,
		`UPDATE users
		 SET rules_accepted_at = CASE WHEN rules_version IS NOT DISTINCT FROM $2
		                              THEN COALESCE(rules_accepted_at, NOW()) ELSE NOW() END,
		     rules_version = $2
		 WHERE id = $1`,
		id, model.RulesVersion)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return ErrNotFound
	}
	return nil
}

// HasAcceptedRules reports whether the user accepted the current rules
// (one primary-key read). An unknown user is false, not an error.
func (r *UserRepo) HasAcceptedRules(ctx context.Context, id string) (bool, error) {
	var ok bool
	err := r.pool.QueryRow(ctx,
		`SELECT `+rulesAcceptedSQL+` FROM users WHERE id = $1`, id).Scan(&ok)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	return ok, err
}

// PublishState reads, in one primary-key read, what RequireRules needs: has
// the user accepted the current rules, is the account banned (#89). An
// unknown user is (false, false), not an error.
func (r *UserRepo) PublishState(ctx context.Context, id string) (accepted, banned bool, err error) {
	err = r.pool.QueryRow(ctx,
		`SELECT `+rulesAcceptedSQL+`, banned_at IS NOT NULL FROM users WHERE id = $1`, id).Scan(&accepted, &banned)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, false, nil
	}
	return accepted, banned, err
}

// GetPasswordHash returns the bcrypt hash of a user's password.
// Returns ErrNotFound if the user does not exist.
func (r *UserRepo) GetPasswordHash(ctx context.Context, id string) (string, error) {
	var hash string
	err := r.pool.QueryRow(ctx, `SELECT password_hash FROM users WHERE id = $1`, id).Scan(&hash)
	if errors.Is(err, pgx.ErrNoRows) {
		return "", ErrNotFound
	}
	return hash, err
}

// Delete removes a user. Every row linked to the user (messages,
// interactions, reactions, unlocks, reports, streaks, badges) is removed
// by ON DELETE CASCADE; a beta signup with the same email is removed too. Like and comment counters on other users' messages
// are kept in sync by the interactions trigger; the unlock counter has no
// DELETE trigger, so it is decremented here in the same transaction.
// Returns ErrNotFound if nothing was deleted.
func (r *UserRepo) Delete(ctx context.Context, id string) error {
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx) //nolint:errcheck // no-op after commit

	// Lock the user row: concurrent inserts referencing this user (an
	// unlock, a like...) wait, so the counter fix below stays exact.
	var email string
	err = tx.QueryRow(ctx, `SELECT email FROM users WHERE id = $1 FOR UPDATE`, id).Scan(&email)
	if errors.Is(err, pgx.ErrNoRows) {
		return ErrNotFound
	}
	if err != nil {
		return err
	}

	if _, err := tx.Exec(ctx,
		`UPDATE messages m
		 SET unlocks_count = GREATEST(m.unlocks_count - 1, 0)
		 FROM message_unlocks u
		 WHERE u.message_id = m.id AND u.user_id = $1 AND m.user_id <> $1`,
		id,
	); err != nil {
		return err
	}

	// beta_signups has no link to users, only the email address. The
	// waitlist stores it in lower case, account emails keep their case.
	if _, err := tx.Exec(ctx, `DELETE FROM beta_signups WHERE lower(email) = lower($1)`, email); err != nil {
		return err
	}

	tag, err := tx.Exec(ctx, `DELETE FROM users WHERE id = $1`, id)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return ErrNotFound
	}
	return tx.Commit(ctx)
}

// rulesAcceptedSQL : vrai si la version en cours des règles est acceptée.
// model.RulesVersion est une constante du code (lettres, chiffres, tirets),
// jamais une saisie : elle peut être écrite dans la requête.
const rulesAcceptedSQL = `COALESCE(rules_version = '` + model.RulesVersion + `', false)`

const userColumns = `id, username, email, avatar_url, is_anonymous, auth_provider, ` + rulesAcceptedSQL + `, created_at, banned_at IS NOT NULL`

func scanUser(row pgx.Row) (*model.User, error) {
	u := &model.User{}
	err := row.Scan(&u.ID, &u.Username, &u.Email, &u.AvatarURL, &u.IsAnonymous, &u.AuthProvider, &u.RulesAccepted, &u.CreatedAt, &u.Banned)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return u, nil
}

// GetByFirebaseUID returns the account linked to a Firebase user, or
// ErrNotFound.
func (r *UserRepo) GetByFirebaseUID(ctx context.Context, uid string) (*model.User, error) {
	return scanUser(r.pool.QueryRow(ctx,
		`SELECT `+userColumns+` FROM users WHERE firebase_uid = $1`, uid))
}

// LinkFirebaseByEmail links a Firebase user to the existing account with
// this email (case-insensitive), only if that account is not linked yet.
// Returns ErrNotFound when there is no such unlinked account. The caller
// must only call it with an email the provider has verified.
//
// The password is erased: GeoNote never verified the email of password
// accounts, so the account may have been created by someone else with the
// victim's address, waiting for the victim to sign in with Google. Erasing
// it cuts that person off; the owner keeps signing in with the provider.
// A banned account is never linked (#89): its password stays, in case the ban
// is lifted; the caller then gets EMAIL_IN_USE, and the password sign-in
// ACCOUNT_BANNED.
func (r *UserRepo) LinkFirebaseByEmail(ctx context.Context, email, uid, provider string) (*model.User, error) {
	return scanUser(r.pool.QueryRow(ctx,
		`UPDATE users SET firebase_uid = $2, password_hash = '', auth_provider = $3
		 WHERE lower(email) = lower($1) AND firebase_uid IS NULL AND banned_at IS NULL
		 RETURNING `+userColumns, email, uid, provider))
}

// GetFirebaseUID returns the Firebase uid linked to an account ("" if
// none), or ErrNotFound.
func (r *UserRepo) GetFirebaseUID(ctx context.Context, id string) (string, error) {
	var uid string
	err := r.pool.QueryRow(ctx, `SELECT COALESCE(firebase_uid, '') FROM users WHERE id = $1`, id).Scan(&uid)
	if errors.Is(err, pgx.ErrNoRows) {
		return "", ErrNotFound
	}
	return uid, err
}

// CreateExternal creates an account for a Firebase user, with an empty
// password (password login is then refused) and the consent recorded like
// Create. Returns ErrUsernameTaken, ErrUserExists (email) or
// ErrFirebaseUIDTaken when a unique constraint fails.
func (r *UserRepo) CreateExternal(ctx context.Context, user *model.User, uid, provider string) error {
	err := r.pool.QueryRow(ctx,
		`INSERT INTO users (username, email, password_hash, firebase_uid, auth_provider,
		                    terms_accepted_at, terms_version, age_confirmed_at)
		 VALUES ($1, $2, '', $3, $4, NOW(), $5, NOW())
		 RETURNING id, created_at`,
		user.Username, user.Email, uid, provider, model.TermsVersion,
	).Scan(&user.ID, &user.CreatedAt)
	user.AuthProvider = provider
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23505" { // unique_violation
		switch pgErr.ConstraintName {
		case "users_username_key":
			return ErrUsernameTaken
		case "users_firebase_uid_key":
			return ErrFirebaseUIDTaken
		default:
			return ErrUserExists
		}
	}
	return err
}

// SearchByUsername searches users by username with ILIKE pattern matching.
func (r *UserRepo) SearchByUsername(ctx context.Context, query string, limit, offset int) ([]model.UserSummary, int, error) {
	pattern := "%" + query + "%"

	// Get total count
	var total int
	err := r.pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM users WHERE username ILIKE $1`,
		pattern,
	).Scan(&total)
	if err != nil {
		return nil, 0, err
	}

	// Get paginated results
	rows, err := r.pool.Query(ctx,
		`SELECT id, username FROM users
		 WHERE username ILIKE $1
		 ORDER BY username ASC
		 LIMIT $2 OFFSET $3`,
		pattern, limit, offset,
	)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	var users []model.UserSummary
	for rows.Next() {
		var u model.UserSummary
		if err := rows.Scan(&u.ID, &u.Username); err != nil {
			return nil, 0, err
		}
		users = append(users, u)
	}
	return users, total, nil
}
