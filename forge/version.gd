class_name ForgeVersion
extends RefCounted
## The engine's version. What each one brought, and what it asks of a game: CHANGELOG.md. Every version
## is a tag in the engine's repository, engine-<VERSION>. Taking one in: docs/UPDATING.md.
##   the last number   fixes; a game needs to do nothing
##   the middle one    something new; games go on as they are
##   the first one     something a game has to change, spelled out in the changelog

const VERSION := "1.19.0"
