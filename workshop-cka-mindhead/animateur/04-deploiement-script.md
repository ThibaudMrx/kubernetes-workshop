# Script animateur — Section 04 : Déploiement & gestion applicative (ArgoCD)

> Boucles taguées **[CŒUR]** / **[BONUS]**. Slides : `slides/04-deploiement.md`. Exos : `exercices/04/`.
> ⚠️ Tout est **lecture seule** sur les `Application` de `ops`. La seule manip d'écriture (exo 3)
> est une **démo animateur** sur une appli jetable, jamais sur `homol-*`.

---

## Boucle 1 — GitOps & état de sync  [CŒUR] · ~28 min

### Concept (5 min) — slides « 2 instances », « pattern Root-Apps », « Sync »

**Ce que tu dis** :
> « Sur ce cluster, on ne fait pas `kubectl apply` à la main pour les applis. La vérité est dans
> Git, ArgoCD réconcilie. Donc pour comprendre un déploiement, on lit Git + l'état ArgoCD, pas le
> cluster d'abord. Deux instances séparées dev et prod, volontairement étanches. »

### Démo (8 min) — commandes EXACTES

```bash
kubectl -n ops get pods | grep argocd
kubectl -n ops get applications.argoproj.io \
  -o custom-columns=NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status,PROJECT:.spec.project
kubectl -n ops get application homologation-dev -o yaml | sed -n '/spec:/,/status:/p'
kubectl get appprojects.argoproj.io -n ops
```

> Ouvre `argocd.dev-ia.headmind.com` pour montrer l'arbre App-of-Apps visuellement.

### Question lancée #1 (2 min)

> « `kubectl edit deployment` dans homol-dev, appli en `selfHeal:true` → ? A) le correctif reste ·
> B) ArgoCD réécrase avec Git · C) l'app se met en pause. »  **Bonne réponse : B.**

### Exo 1 (12 min) — `exercices/04` ex.1 · 🟢

### Débrief (3 min) — pièges

- **B** : selfHeal réapplique Git → on commit, on n'`edit` pas.
- `OutOfSync` (dérive) ≠ `Degraded` (santé). `Synced + Degraded` = Git fautif (mauvaise image).
- Lire `.status.operationState.message` pour la cause d'un sync KO.

---

## Boucle 2 — Helm vs Kustomize, où changer une valeur  [CŒUR] · ~22 min

### Concept (4 min) — slides « Helm vs Kustomize », « PGAdmin »

**Ce que tu dis** :
> « ArgoCD rend Helm ET Kustomize. Le mainteneur doit reconnaître lequel une appli utilise pour
> savoir OÙ changer une valeur : un `values.yaml` Helm, ou un overlay Kustomize. »

### Démo (5 min)

```bash
kubectl -n ops get application homologation-dev -o yaml | sed -n '/source:/,/destination:/p'
helm list -A
kubectl -n tools get pods,svc,ingress      # PGAdmin : où il est, d'où viennent ses accès
```

### Question lancée #2 (2 min)

> « Changer durablement les replicas d'une appli auto-sync ? A) kubectl scale · B) modifier Git ·
> C) éditer l'Application. »  **Bonne réponse : B.**

### Exo 2 (10 min) — `exercices/04` ex.2 · 🟢

### Débrief (3 min) — pièges

- Source : `spec.source.helm` vs `spec.source.kustomize`.
- `kubectl scale` en auto-sync = éphémère (réécrasé).
- PGAdmin : pas de mot de passe en dur → vient d'OpenBao via ESO (transition section 5).

---

## Boucle 3 — Voir selfHeal réconcilier  [BONUS] · ~12 min (DÉMO animateur)

### Démo (8 min) — sur appli JETABLE uniquement

```bash
kubectl -n <ns-demo> scale deployment <demo> --replicas=5
watch kubectl -n ops get application <demo-app> \
  -o custom-columns=SYNC:.status.sync.status,HEALTH:.status.health.status
# OutOfSync → Synced (Git réappliqué)
```

### Débrief (3 min)

- `prune:true` : retirer un manifest de Git **supprime** l'objet → puissant et dangereux.
- D'où les revues de MR GitLab avant merge.

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| 1 — GitOps & sync | CŒUR | 28 min | garder l'exo + l'UI ArgoCD |
| 2 — Helm/Kustomize | CŒUR | 22 min | garder Q2 ; exo en démo si retard |
| 3 — selfHeal live | BONUS | 12 min | **couper** ou raconter l'incident à la place |
