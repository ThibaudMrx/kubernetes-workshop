<!-- Section 04 — Déploiement & gestion applicative. Pas de frontmatter (head dans 00). -->
<!-- _class: lead -->

# 04 — Déploiement & gestion applicative

GitOps avec ArgoCD : le cluster suit Git, pas l'inverse

---

# Pourquoi cette section

Sur ce cluster, **on ne fait pas `kubectl apply` à la main** pour les applis. La source de
vérité est **Git**, et **ArgoCD** réconcilie le cluster vers l'état déclaré.

> Conséquence pour le mainteneur : pour comprendre « pourquoi c'est déployé comme ça », on lit
> **Git** et l'**état de sync ArgoCD**, pas le cluster en premier.

---

# ArgoCD — 2 instances séparées

| Instance | Périmètre | Accès |
|----------|-----------|-------|
| **dev/staging** | ce cluster (le nôtre) | `argocd.dev-ia.headmind.com` |
| **prod** (à venir) | cluster prod | `[à compléter par Thibaud]` |

- Séparation **volontaire** : un incident sur l'instance dev ne peut pas toucher la prod.
- ArgoCD tourne dans le namespace **`ops`**.

```bash
kubectl -n ops get pods                       # argocd-server, repo-server, application-controller…
kubectl -n ops get applications.argoproj.io   # ce qui est géré
```

---

# Le pattern : Root-Apps / Root-Projects / ApplicationSets

**App of Apps** : une `Application` racine ne déploie pas une appli, elle déploie **d'autres
`Application`**. On versionne l'arborescence entière dans Git.

```
 Root-Projects  ──► crée les AppProject (<projet>-<env>) : périmètres & permissions
 Root-Apps      ──► crée les Application (une par appli/env)
 ApplicationSet ──► génère N Application depuis un générateur (liste, Git, cluster)
```

- **AppProject** = mur de sécurité ArgoCD : quelles sources Git, quels namespaces/destinations,
  quels kinds une appli a le droit de déployer. Convention : `<projet>-<env>`
  (`homologation-dev`, `csrd-prod`).

---

# Sync : comment l'état désiré devient réel

- **Sync status** : `Synced` (cluster = Git) ou `OutOfSync` (dérive détectée).
- **Health** : `Healthy` / `Progressing` / `Degraded` (santé réelle des objets).
- **Sync policy** : *manual* (un humain clique) ou *automated* (auto-sync), avec options
  **`prune`** (supprimer ce qui n'est plus en Git) et **`selfHeal`** (annuler les modifs hors-Git).

```bash
kubectl -n ops get applications.argoproj.io \
  -o custom-columns=NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status
argocd app get homologation-dev      # si CLI argocd dispo
```

---

<!-- _class: lead -->

# ❓ Question lancée #1

**Un dev corrige un bug en faisant `kubectl edit deployment` directement dans `homol-dev`.
L'`Application` ArgoCD a `selfHeal: true`. Que se passe-t-il ?**

A) Le correctif reste : ArgoCD respecte les modifs manuelles

B) ArgoCD **annule** le correctif et **remet l'état de Git**

C) L'Application passe `Degraded` et se met en pause

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Lire l'état GitOps  🟢 Read-only

**But** : savoir répondre à « est-ce déployé, et conforme à Git ? ».

1. Liste les `Application` de `ops` avec leur **sync status** et leur **health**.
2. Prends `homologation-dev` : trouve son **AppProject**, son **repo Git source** et le
   **chemin/branche** déployés.
3. Repère une appli `OutOfSync` ou `Degraded` (s'il y en a) et lis la cause dans son `status`.

> Détail : `exercices/04/` ex.1 · ~12 min.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** `selfHeal: true` = ArgoCD **réapplique Git** et écrase la modif manuelle.
  → On **ne corrige pas** un bug par `kubectl edit` sur une appli GitOps : on commit dans Git.
- `OutOfSync` ≠ panne : c'est une **dérive** Git↔cluster. `Degraded` = santé réelle KO.
- Piège : une appli `Synced + Degraded` = Git est respecté mais l'appli plante (image KO, CrashLoop).

---

# Helm vs Kustomize — les deux coexistent

| | Helm | Kustomize |
|--|------|-----------|
| Principe | **templates** + `values.yaml` | **overlays** qui patchent une base |
| Force | packaging, charts tiers (ingress-nginx, Longhorn…) | rester en YAML pur, par environnement |
| Chez nous | charts d'opérateurs & briques | surcharges `dev`/`staging`/`prod` d'une même base |

```bash
helm list -A                          # releases Helm présentes
kubectl kustomize <dossier-overlay>   # rendre un overlay localement (lecture)
```

> ArgoCD sait rendre les deux. Le mainteneur doit **reconnaître** lequel une appli utilise pour
> savoir **où** changer une valeur (`values.yaml` Helm vs `kustomization.yaml`).

---

# PGAdmin & gestion des bases

- **PGAdmin** tourne dans le namespace **`tools`** ; UI exposée via ingress
  (`[à compléter par Thibaud]`).
- Sert à inspecter les bases Postgres applicatives (ex. `postgres.homol-dev.svc.cluster.local:5432`).
- Les **credentials** ne sont pas en dur : ils viennent d'OpenBao via External Secrets (section 5).

```bash
kubectl -n tools get pods,svc,ingress
```

> Le mainteneur sait **où** est PGAdmin et **d'où** viennent ses accès, sans stocker de mot de passe.

---

<!-- _class: lead -->

# ❓ Question lancée #2

**Pour changer durablement le nombre de replicas d'une appli gérée par ArgoCD en auto-sync,
on… ?**

A) `kubectl scale deployment ...` sur le cluster

B) On modifie la valeur **dans Git** (values Helm / overlay Kustomize) et on laisse sync

C) On édite l'`Application` ArgoCD à la main

*(On vote.)*

---

# 🛠️ Exercice 2 — Helm ou Kustomize ?  🟢 Read-only

**But** : reconnaître la mécanique d'une appli pour savoir où agir.

1. Pour `homologation-dev`, détermine si la source ArgoCD est **Helm** ou **Kustomize**.
2. Localise **où** se change le nombre de replicas (le fichier exact dans le repo Git).
3. Liste les **releases Helm** du cluster et dis lesquelles sont des **opérateurs** (plateforme)
   vs des **applis**.

> Détail : `exercices/04/` ex.2 · ~10 min.

---

# ✅ Débrief 2 — les pièges

- **Réponse #2 : B.** En auto-sync, toute modif hors-Git est éphémère (selfHeal/prune).
  Le seul changement durable passe par **Git** → commit → sync.
- Reconnaître la source : `spec.source.helm` vs `spec.source.kustomize` dans l'`Application`.
- Piège `prune` : retirer un manifest de Git **supprime** l'objet du cluster au prochain sync.

---

# Pour aller plus loin

- ArgoCD App-of-Apps · ApplicationSet · AppProject · Helm · Kustomize → `references.md`.
- Convention `AppProject = <projet>-<env>` & dépôts GitOps → DAT Cluster §[à compléter par Thibaud].
- Registry `registry.headmind.com` (PAT GitLab, scope `read_registry`) → DAT §[à compléter].

> Prochaine section : **Secrets** — OpenBao, External Secrets, et l'unseal Shamir.
