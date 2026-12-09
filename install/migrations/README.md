# Migrations

`act1-update` runs, as root and in version order, every `VERSION.sh` here that is newer than
the version being replaced and not newer than the one being installed (e.g. `2027.03.sh`):
one-time changes an update needs beyond the packages, the repository and `act1-setup`
(converting a setting, removing an old file, …). Argument: the Act I user name.
Write them so that running one twice does no harm.
