# Exercices — Section 04 : Déploiement & gestion applicative (ArgoCD)

> Compagnon détaillé de `slides/04-deploiement.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).
>
> ⚠️ Les `Application` ArgoCD vivent dans `ops` (plateforme) : **lecture seule**. On ne `sync`
> pas, on ne `delete` pas. On observe.

---

## Exercice 1 — Lire l'état GitOps  🟢

**Objectif** : répondre à « est-ce déployé, et conforme à Git ? ».

1. Liste toutes les `Application` de `ops` avec leur **sync status** et leur **health**.
2. Prends `homologation-dev` :
   - quel **AppProject** la gouverne ?
   - quel **repo Git**, quelle **branche/révision**, quel **chemin** sont déployés ?
   - quelle **destination** (cluster + namespace) ?
3. S'il existe une appli `OutOfSync` ou `Degraded`, lis la cause dans son `.status` (conditions,
   `operationState`, messages).

**Question de compréhension** : quelle différence entre `OutOfSync` et `Degraded` ? Une appli
peut-elle être `Synced` **et** `Degraded` en même temps ? Qu'est-ce que ça voudrait dire ?

---

## Exercice 2 — Helm ou Kustomize ?  🟢

**Objectif** : reconnaître la mécanique d'une appli pour savoir **où** changer une valeur.

1. Pour `homologation-dev`, regarde `spec.source` de l'`Application` : section `helm` ou
   `kustomize` ? Conclus.
2. À partir du repo/chemin, identifie **le fichier exact** où l'on changerait le nombre de
   replicas (un `values.yaml` Helm, ou un patch/`kustomization.yaml`).
3. Liste les **releases Helm** du cluster (`helm list -A`) et range-les : opérateurs/plateforme
   (ingress-nginx, longhorn, metallb, external-secrets…) vs applis métier.

**Question de compréhension** : si tu fais `kubectl scale deployment` sur cette appli en
auto-sync, combien de temps ton changement « tient » ? Pourquoi ?

---

## Exercice 3 (BONUS) — Simuler une dérive et la voir réconcilier  🟡 / 🔴 (démo animateur)

**Objectif** : observer `selfHeal` en action — **sans toucher à une appli de prod**.

> ⚠️ À faire **uniquement** par l'animateur, sur une `Application` jetable pointant un namespace
> `workshop-*`, ou en lecture d'un cas déjà survenu. Ne PAS expérimenter sur `homol-*`.

1. (Animateur) Sur une appli de démo auto-sync (`selfHeal`/`prune`), modifier un Deployment à la
   main (`kubectl scale`).
2. Observer l'`Application` passer `OutOfSync` puis revenir `Synced` (ArgoCD réapplique Git).
3. Conclure sur ce que ça implique pour un correctif « rapide » fait hors Git.

**Question de compréhension** : avec `prune: true`, que se passe-t-il si on **retire** un manifest
de Git ? Et c'est souhaitable ou dangereux selon le contexte ?
