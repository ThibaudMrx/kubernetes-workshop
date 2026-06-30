# Exercices — Section 07 : Patterns de pods

> Compagnon détaillé de `slides/07-patterns-pods.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).

---

## Exercice 1 — Lire un pod multi-conteneurs  🟢

**Objectif** : naviguer entre initContainers, sidecars et conteneur principal.

1. Choisis un pod de `homol-dev`. Liste ses `initContainers` et ses `containers` (noms).
2. Affiche les logs d'**un** conteneur précis avec `-c` : d'abord un initContainer, puis le
   conteneur principal.
3. Si tu trouves (ou simules en section suivante) un pod en `Init:*`, identifie **lequel** des
   initContainers bloque et **pourquoi** (events `describe` + logs `-c`).

**Question de compréhension** : sur un pod en `Init:CrashLoopBackOff`, pourquoi est-il inutile de
lire les logs du conteneur **principal** ?

---

## Exercice 2 (BONUS) — Construire le pattern soi-même  🟡

**Objectif** : voir un initContainer bloquant, puis débloquant, et un sidecar.

> Dans `workshop-<ton-prenom>`. Manifest `manifests/init-sidecar-demo.yaml`.

1. Déploie le pod : l'initContainer `wait-dep` attend un Service **inexistant** → le pod reste
   `Init:0/1`. Lis l'état et les logs de l'init.
2. Crée le Service attendu (`dep`) → l'init réussit, le conteneur principal démarre, le **sidecar**
   `logger` se lance.
3. Lis successivement : `logs -c wait-dep`, `logs -c logger`, `logs -c app`.

**Question de compréhension** : le **sidecar** (`restartPolicy: Always` en initContainer) démarre-t-il
**avant** ou **après** le conteneur principal ? Pourquoi ce choix est-il important pour un proxy
ou un agent de logs ?
