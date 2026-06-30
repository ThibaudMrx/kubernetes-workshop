# Exercices — Section 05 : Secrets (OpenBao + ESO)

> Compagnon détaillé de `slides/05-secrets.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).
>
> ⚠️ OpenBao (`openbao`) et les secrets de `homol-*` sont **plateforme** : lecture seule. L'unseal
> réel est une **démo animateur**. On n'expérimente pas l'unseal en production de secrets.

---

## Exercice 1 — Diagnostiquer la chaîne du secret  🟢

**Objectif** : remonter d'un « secret manquant » jusqu'à sa source.

1. Donne l'état d'OpenBao : `Sealed: true/false`, `Total Shares`, `Threshold`.
2. Pour `homol-dev`, trouve :
   - l'`ExternalSecret` `postgres` et son état (`SecretSynced` ?),
   - le `SecretStore`/`ClusterSecretStore` qu'il utilise,
   - le **chemin OpenBao** ciblé (`dev/homologation/postgres`).
3. Vérifie que le `Secret` Kubernetes résultant existe (sans afficher sa valeur en clair inutilement).

**Question de compréhension** : si tu vois OpenBao `Running` mais `Sealed: true`, et l'
`ExternalSecret` en erreur — par quoi commences-tu, et **pourquoi recréer le Secret k8s à la
main est une fausse bonne idée** ?

---

## Exercice 2 — Lire une rotation (sans la faire)  🟢

**Objectif** : savoir où une rotation s'opère et comment vérifier qu'elle a pris.

1. Lis le `refreshInterval` de l'`ExternalSecret` `postgres` de `homol-dev`.
2. Trouve la date de **dernière synchronisation** et l'état dans `describe`.
3. Rédige (sur papier) la procédure complète d'une rotation de mot de passe Postgres :
   - où change-t-on la valeur ?
   - comment vérifier qu'ESO a propagé ?
   - faut-il redémarrer le pod applicatif ? (selon montage env vs volume)

**Question de compréhension** : pourquoi modifier directement le `Secret` Kubernetes ne « tient »
pas dans le temps sur ce cluster ?

---

## Exercice 3 (BONUS) — Simuler la chaîne ESO dans ton bac-à-sable  🟡

**Objectif** : comprendre `SecretStore` → `ExternalSecret` → `Secret` sur un cas jouet.

> Faisable **si** un chemin OpenBao de test et un SecretStore utilisable depuis `workshop-*` sont
> fournis (`[à compléter par Thibaud]`). Sinon, rester sur la lecture (exos 1-2).

1. Crée un `ExternalSecret` dans `workshop-<ton-prenom>` pointant un chemin de test OpenBao.
2. Observe la création automatique du `Secret` Kubernetes correspondant.
3. Mets l'`ExternalSecret` en erreur volontairement (mauvais chemin) et lis le message.

**Question de compréhension** : qui **crée** réellement l'objet `Secret` — toi, ou un contrôleur ?
Que se passe-t-il si tu supprimes le `Secret` mais pas l'`ExternalSecret` ?
