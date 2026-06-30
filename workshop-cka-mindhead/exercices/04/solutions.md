# Solutions — Section 04 : Déploiement & gestion applicative

---

## Exercice 1 — Lire l'état GitOps

```bash
# 1. Vue d'ensemble sync + health
kubectl -n ops get applications.argoproj.io \
  -o custom-columns=NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status,PROJECT:.spec.project

# 2. Détail de homologation-dev
kubectl -n ops get application homologation-dev -o yaml | sed -n '/spec:/,/status:/p'
#   spec.project            → l'AppProject
#   spec.source.repoURL     → repo Git
#   spec.source.targetRevision → branche/tag
#   spec.source.path        → chemin
#   spec.destination        → cluster + namespace

# 3. Cause d'un OutOfSync / Degraded
kubectl -n ops get application <app> -o jsonpath='{.status.conditions}'
kubectl -n ops get application <app> -o jsonpath='{.status.operationState.message}'
# (ou, si CLI dispo)  argocd app get <app>
```

**Réponse compréhension** :
- `OutOfSync` = **dérive déclarative** : le cluster ne correspond plus à Git (peu importe que ça
  tourne).
- `Degraded` = **santé réelle** KO : les objets existent mais ne vont pas bien (CrashLoop, image
  introuvable, probe rouge).
- Oui, `Synced + Degraded` est possible et fréquent : **Git est respecté à la lettre, mais
  l'appli plante** (ex. mauvaise image commitée). C'est le cas le plus instructif : le problème
  est dans Git, pas dans une dérive.

---

## Exercice 2 — Helm ou Kustomize ?

```bash
kubectl -n ops get application homologation-dev -o yaml | sed -n '/source:/,/destination:/p'
# Présence de .spec.source.helm.{values,valueFiles}  → Helm
# Présence de .spec.source.kustomize / fichier kustomization.yaml dans le path → Kustomize

helm list -A     # releases : opérateurs (ingress-nginx, longhorn, metallb, external-secrets) vs applis
```

**Réponse compréhension** : en auto-sync, un `kubectl scale` « tient » jusqu'au prochain cycle de
réconciliation (quelques minutes max, ou immédiat si `selfHeal`) — puis ArgoCD **réécrase** avec
Git. Le replicas durable se change **dans Git** : `values.yaml` (Helm) ou patch d'overlay
(Kustomize), commit, sync.

---

## Exercice 3 (BONUS) — Simuler une dérive (démo animateur)

```bash
# Sur une Application de DÉMO (jamais homol-*), auto-sync + selfHeal :
kubectl -n <ns-demo> scale deployment <demo> --replicas=5
watch kubectl -n ops get application <demo-app> \
  -o custom-columns=SYNC:.status.sync.status,HEALTH:.status.health.status
# → passe OutOfSync, puis ArgoCD réapplique Git → revient Synced, replicas d'origine
```

**Réponse compréhension** : avec `prune: true`, retirer un manifest de Git fait **supprimer**
l'objet correspondant du cluster au prochain sync. Souhaitable pour garder le cluster propre
(pas d'objets fantômes), mais **dangereux** si on retire par erreur un manifest critique : la
suppression suit Git aveuglément. D'où l'importance des revues de merge request côté GitLab.
