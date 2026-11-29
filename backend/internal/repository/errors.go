package repository

import "errors"

var ErrNotFound = errors.New("resource not found")

// ErrUserExists : email ou pseudo deja utilise (contrainte d'unicite).
var ErrUserExists = errors.New("email ou pseudo deja utilise")
