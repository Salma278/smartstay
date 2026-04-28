# SmartStay

[![Backend Express CI](https://github.com/Salma278/SmartStay/actions/workflows/backend-express-ci.yml/badge.svg)](https://github.com/Salma278/SmartStay/actions/workflows/backend-express-ci.yml)

Application de recherche de logement et de gestion de colocation etudiante.

## Backend principal

Le backend Express + IA est documente ici:
- [backend-express/README.md](backend-express/README.md)

## CI

Le workflow GitHub Actions actif:
- `.github/workflows/backend-express-ci.yml`

Jobs:
- `unit-tests`
- `integration-db-tests`

## Protection de branche recommandee (GitHub)

Pour la branche `main`, activer:
- `Require a pull request before merging`
- `Require approvals` (minimum 1)
- `Require status checks to pass before merging`
- Checks obligatoires:
  - `unit-tests`
  - `integration-db-tests`
- `Require branches to be up to date before merging`
- `Require conversation resolution before merging`
- `Do not allow bypassing the above settings`
