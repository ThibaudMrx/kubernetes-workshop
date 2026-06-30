# Script animateur — Section 02 : Sécurité & contrôle d'accès

> Boucles taguées **[CŒUR]** / **[BONUS]**. Commandes à taper telles quelles.
> Slides : `slides/02-securite.md`. Exos : `exercices/02/`.

**Pré-requis** : le RBAC du workshop (`exercices/02/manifests/workshop-rbac-setup.yaml`) est
**déjà appliqué**. Il sert ici de support : on le lit ensemble pour expliquer Role vs ClusterRole.

---

## Boucle 1 — AUTHN / AUTHZ : qui es-tu, as-tu le droit  [CŒUR] · ~25 min

### Concept (5 min) — slides « AUTHN », « AUTHZ : 4 objets », « matrice HeadMind », « ServiceAccounts »

**Ce que tu dis** :
> « L'apiserver est la seule porte, et elle a 3 sas : authn (qui es-tu), authz (as-tu le droit),
> admission (la requête est-elle conforme). Surprise : Kubernetes **ne stocke aucun utilisateur**.
> Ton identité, c'est le `CN` d'un certificat. Les pods, eux, ont une identité stockée : le
> ServiceAccount. »

### Démo (6 min) — commandes EXACTES

```bash
kubectl auth whoami
kubectl config view --minify
kubectl auth can-i --list -n homol-dev
# Reproduire le cas d'un dev (lecture logs seulement)
kubectl auth can-i delete pods    -n homol-dev --as=dev-user --as-group=devs
kubectl auth can-i get    pods/log -n homol-dev --as=dev-user --as-group=devs
# Lire le RBAC du workshop ensemble (Role local vs ClusterRole)
kubectl -n workshop-yacine get role,rolebinding
kubectl get clusterrole workshop-reader -o yaml | sed -n '/rules/,$p'
```

### Question lancée #1 (2 min)

> « Un "utilisateur" kubectl, c'est quoi côté k8s ? A) objet User dans etcd · B) le CN d'un cert ·
> C) une ligne dans /etc/passwd. »  **Bonne réponse : B.**

### Exo 1 (10 min) — `exercices/02` ex.1 · 🟢

### Débrief (3 min) — pièges

- **B** : pas d'objet User → on révoque un accès en retirant le **binding** / le **cert**.
- `auth can-i --as=` n'exécute rien → outil n°1 pour reproduire « j'ai pas le droit ».
- RBAC **sans deny** : l'absence de grant = refus. Ne cherche pas une « règle qui interdit ».

---

## Boucle 2 — RBAC pratique  [CŒUR] · ~22 min

### Concept (3 min) — rappel slide « AUTHZ : 4 objets, 2 axes »

**Ce que tu dis** :
> « 4 objets, 2 axes : Role/ClusterRole pour *définir*, (Cluster)RoleBinding pour *attribuer*.
> Truc utile : un RoleBinding peut pointer un ClusterRole → on réutilise un rôle "lecture"
> namespace par namespace. »

### Démo (4 min)

```bash
# Montrer comment ArgoCD a son identité + ses droits
kubectl -n ops get sa
kubectl -n ops get rolebinding,clusterrolebinding -o wide | grep -i argocd
```

### Exo 2 (12 min) — `exercices/02` ex.2 · 🟡

Les binômes créent SA + Role + RoleBinding dans leur namespace et testent `can-i`.

### Débrief (3 min) — pièges

- Tester avec `--as=system:serviceaccount:<ns>:<sa>` (format exact du sujet SA).
- Ajouter `pods/log` est une **ressource distincte** de `pods` : oublier `pods/log` = pas de logs.
- Un `RoleBinding` est **namespacé** : il n'accorde rien hors de son namespace, même avec un ClusterRole.

---

## Boucle 3 — Admission controllers  [CŒUR] · ~20 min

### Concept (4 min) — slides « ADMISSION », « L'ordre compte »

**Ce que tu dis** :
> « Après authn/authz, la requête passe l'admission : les Mutating modifient (sidecars, defaults),
> les Validating acceptent ou rejettent. Ordre **non négociable** : Mutating PUIS Validating. »

### Démo (5 min)

```bash
kubectl get mutatingwebhookconfigurations
kubectl get validatingwebhookconfigurations
# Faire rejeter un pod par une ResourceQuota (dans un ns workshop de démo)
kubectl apply -f exercices/02/manifests/resourcequota-demo.yaml   # adapter le ns
kubectl -n workshop-<demo> run no-req --image=<pause-interne> --restart=Never
# → Forbidden: must specify requests...
```

### Question lancée #2 (2 min)

> « Ordre des admission controllers ? A) Validating puis Mutating · B) Mutating puis Validating ·
> C) ordre alphabétique. »  **Bonne réponse : B.** (L'intuition dit souvent A.)

### Exo 3 (9 min) — `exercices/02` ex.3 · 🟡

### Débrief (3 min) — pièges

- **B** : on mute d'abord (compléter), on valide ensuite le résultat final.
- Le rejet a lieu **avant etcd** → l'objet refusé n'existe jamais.
- ⚠️ Lien section 8 : un webhook en `failurePolicy: Fail` dont le service est **down** bloque
  **toutes** les créations de son type → cause possible de « plus rien ne se déploie ».

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| 1 — AUTHN/AUTHZ | CŒUR | 25 min | garder l'exo `can-i` (réflexe diag clé) |
| 2 — RBAC pratique | CŒUR | 22 min | exo possible en démo guidée si retard |
| 3 — Admission | CŒUR | 20 min | garder Q2 (contre-intuitive) ; exo en démo si besoin |

> La rotation des certs (slide de fin) est **mentionnée ici, traitée en section 8**. Ne pas la
> dérouler maintenant : juste « retenez que ça expire à 1 an ».
