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
