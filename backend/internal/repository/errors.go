package repository

import "errors"

var ErrNotFound = errors.New("resource not found")

// ErrUserExists : email ou pseudo deja utilise (contrainte d'unicite).
var ErrUserExists = errors.New("email ou pseudo deja utilise")

// Errors returned by CreateExternal (which unique constraint failed).
var (
	ErrUsernameTaken    = errors.New("pseudo deja utilise")
	ErrFirebaseUIDTaken = errors.New("compte Firebase deja lie")
)

// ErrBanned: the author's account is banned (#89, users.banned_at). Notes and
// comments are inserted only while banned_at is NULL, checked under a lock on
// the user row, so a ban in progress waits for them or refuses them.
var ErrBanned = errors.New("account banned")
