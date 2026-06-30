# Script animateur — Section 05 : Secrets (OpenBao + ESO)

> Boucles taguées **[CŒUR]** / **[BONUS]**. Slides : `slides/05-secrets.md`. Exos : `exercices/05/`.
> Objectif central (cadré avec Thibaud) : **que tout le monde sache unseal OpenBao** quand il
> tombe ou qu'un nœud redémarre. Le reste est du contexte autour de ce réflexe.

---

## Boucle 1 — La chaîne du secret & l'unseal  [CŒUR] · ~30 min

### Concept (6 min) — slides « La chaîne du secret », « OpenBao côté k8s », « Pourquoi scellé »

**Ce que tu dis** :
> « Les mots de passe ne sont ni dans Git ni en dur. Ils sont dans OpenBao, et ESO les recopie en
> Secrets k8s. Le piège qu'on a vécu : OpenBao redémarre, il se re-scelle, et d'un coup plus rien
> ne démarre. Donc la compétence n°1 de cette section : reconnaître un Bao scellé et l'unseal. »

### Démo (8 min) — commandes EXACTES

```bash
kubectl -n openbao get pods
kubectl -n openbao exec -it <bao-pod> -- bao status      # montrer Sealed + Threshold
# La chaîne ESO :
kubectl -n homol-dev get externalsecret postgres
kubectl -n homol-dev describe externalsecret postgres
kubectl -n homol-dev get secret postgres-credentials
```

**Démo unseal (si Bao de démo / non critique, sinon expliquer au tableau)** :

```bash
kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # part 1
kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # part 2
kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # part 3 (seuil)
kubectl -n openbao exec -it <bao-pod> -- bao status            # Sealed: false
```

> ⚠️ Insister : **personne n'a toutes les parts**. Il faut plusieurs personnes. Détenteurs :
> `[à compléter par Thibaud]`. C'est un choix de sécurité, pas une contrainte subie.

### Question lancée #1 (2 min)

> « Pod Bao `Running` mais les applis ne démarrent plus après reboot. Cause ? A) ESO cassé ·
> B) Bao scellé, à unseal · C) ExternalSecret supprimés. »  **Bonne réponse : B.**

### Exo 1 (12 min) — `exercices/05` ex.1 · 🟢

### Débrief (3 min) — pièges

- `Running ≠ Unsealed`. Réflexe : `bao status` → unseal si `Sealed: true`.
- ESO **copie**, ne fabrique pas : source scellée → `SecretSyncedError`.
- Recréer le Secret k8s à la main = pansement réécrasé au prochain sync. On répare la **source**.

---

## Boucle 2 — Rotation des credentials  [CŒUR] · ~20 min

### Concept (4 min) — slides « Rotation des credentials »

**Ce que tu dis** :
> « Changer un mot de passe = le changer DANS OpenBao, pas dans le Secret k8s ni dans Git. ESO
> propage. Et selon le montage — env ou volume — il faut parfois redémarrer le pod. »

### Démo (4 min)

```bash
kubectl -n homol-dev get externalsecret postgres -o jsonpath='{.spec.refreshInterval}{"\n"}'
kubectl -n homol-dev describe externalsecret postgres | sed -n '/Status/,$p'
```

### Question lancée #2 (2 min)

> « Changer le mot de passe Postgres de homol-dev → on modifie ? A) le Secret k8s · B) la valeur
> dans OpenBao (ESO resync) · C) le values.yaml Git. »  **Bonne réponse : B.**

### Exo 2 (10 min) — `exercices/05` ex.2 · 🟢

### Débrief (3 min) — pièges

- Vérité = OpenBao. Secret k8s = copie réécrasée. Git = ne contient pas le secret.
- `refreshInterval` : compromis vitesse de propagation / charge sur Bao.
- Secret en **env** → restart pod nécessaire ; en **volume projeté** → maj sans restart.

---

## Boucle 3 — Chaîne ESO en bac-à-sable  [BONUS] · ~12 min

> Seulement si chemin de test + SecretStore dispo (`[à compléter par Thibaud]`).

### Exo 3 (10 min) — `exercices/05` ex.3 · 🟡

### Débrief (2 min)

- C'est le **contrôleur ESO** qui crée le Secret ; le supprimer → il le recrée.
- Même logique de réconciliation qu'ArgoCD.

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| 1 — Chaîne + unseal | CŒUR | 30 min | **incompressible** : c'est le but de la section |
| 2 — Rotation | CŒUR | 20 min | garder Q2 ; exo en lecture rapide si retard |
| 3 — ESO bac-à-sable | BONUS | 12 min | **couper** si pas de chemin de test dispo |

> Si une seule chose doit rester de la journée pour Yacine : **`bao status` → `bao operator
> unseal` jusqu'au seuil**. Le faire répéter à voix haute.
