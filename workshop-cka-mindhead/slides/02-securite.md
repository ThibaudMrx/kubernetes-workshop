<!-- Section 02 — Sécurité et contrôle d'accès. Pas de frontmatter (head dans 00). -->
<!-- _class: lead -->

# 02 — Sécurité & contrôle d'accès

Qui a le droit de parler à la porte **6443**, et pour faire quoi

---

# Pourquoi cette section

L'apiserver est la **seule porte**. Toute requête y passe par 3 étages :

```
  requête ──►  AUTHN  ──►  AUTHZ  ──►  ADMISSION  ──►  etcd
            (qui es-tu?) (as-tu le   (la requête est-elle
                          droit?)     conforme / mutée ?)
```

> En tant que mainteneur : 90% des « ça marche pas » d'accès se règlent avec **`kubectl auth
> can-i`** et la lecture d'un **RoleBinding**. On apprend à lire ces 3 étages.

---

# AUTHN — kubeconfig, certs, tokens

- **Kubernetes ne stocke pas d'utilisateurs.** Pas d'objet `User`. L'identité vient de
  l'extérieur : un **certificat client** ou un **token**.
- Un **certificat client** : `CN=` → le nom d'utilisateur, `O=` → les groupes.
- Un **ServiceAccount** (lui, est un objet k8s) s'authentifie par **token** (JWT) monté dans le pod.

```bash
# Qui suis-je, vu par l'apiserver ?
kubectl auth whoami
# Le contexte courant : cluster (6443), user, namespace
kubectl config current-context
kubectl config view --minify
```

> Nos accès : DSI & MLOPS via certs/contexts cluster-admin en dev ; devs via accès restreint.

---

# AUTHZ — RBAC : 4 objets, 2 axes

|  | Portée **namespace** | Portée **cluster** |
|--|----------------------|--------------------|
| **Définir des droits** | `Role` | `ClusterRole` |
| **Attribuer à un sujet** | `RoleBinding` | `ClusterRoleBinding` |

- Un **sujet** = un User, un Group, ou un ServiceAccount.
- RBAC est **additif et sans déni** : pas de règle « interdire ». Ce qui n'est pas accordé est refusé.
- Astuce puissante : un **RoleBinding** peut référencer un **ClusterRole** → réutiliser un rôle
  type « lecture » namespace par namespace.

---

# RBAC — la matrice HeadMind

| Sujet | Dev/staging | Prod (à venir) |
|-------|-------------|----------------|
| **DSI** | `cluster-admin` | `cluster-admin` |
| **MLOPS** | `cluster-admin` | **lecture** |
| **Devs** | **lecture des logs** sur **leurs** namespaces dev | — |

```bash
# Vérifier un droit, pour soi ou pour quelqu'un d'autre
kubectl auth can-i create pods -n workshop-yacine
kubectl auth can-i get pods -n homol-dev --as=dev-user --as-group=devs
kubectl auth can-i --list -n homol-dev          # tout ce que je peux faire ici
```

> Réflexe diag #1 : « il dit qu'il n'a pas le droit » → `auth can-i --as=<lui>` reproduit son cas.

---

# ServiceAccounts — l'identité des pods

- Tout pod tourne avec un **ServiceAccount** (`default` si non précisé) du **même namespace**.
- Son token est monté dans le pod (`/var/run/secrets/kubernetes.io/serviceaccount/`) — sauf si
  on coupe `automountServiceAccountToken: false`.
- C'est l'identité qu'utilisent ArgoCD, ESO, les contrôleurs… pour parler à l'apiserver.

```bash
kubectl -n ops get sa
kubectl -n ops get rolebinding,clusterrolebinding -o wide | grep argocd
```

> Piège sécurité : laisser le token `default` monté dans un pod applicatif qui n'en a pas besoin.

---

<!-- _class: lead -->

# ❓ Question lancée #1

**Sur ce cluster, à quoi correspond un « utilisateur » `kubectl` côté Kubernetes ?**

A) Un objet `User` stocké dans etcd, créé par l'admin

B) Rien de stocké : c'est le **`CN`** d'un certificat client (le groupe = `O`)

C) Une entrée dans un fichier `/etc/passwd` sur le master

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Lire son identité & ses droits  🟢 Read-only

**But** : savoir répondre à « qu'est-ce que je peux faire, et en tant que qui ? ».

1. Affiche ton identité (`whoami`) et ton contexte courant.
2. Liste ce que tu peux faire dans `homol-dev`, puis dans `workshop-<ton-prenom>`.
3. Reproduis le cas d'un dev : peut-il `delete` un pod dans `homol-dev` ? Et `get logs` ?

> Détail : `exercices/02/` ex.1 · ~10 min.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** Pas d'objet `User`. L'identité = `CN`/`O` du certificat (ou le token d'un SA).
  → On ne « supprime » pas un user dans k8s : on **révoque son cert** / retire ses bindings.
- `auth can-i --as=...` **n'exécute rien** : il interroge l'autorisation. Sûr en read-only.
- Un `RoleBinding` absent ≠ droit refusé explicitement : RBAC **n'a pas de deny**, juste l'absence.

---

# ADMISSION — après authn/authz, avant etcd

Une fois authentifié et autorisé, la requête passe les **admission controllers** :

- **Mutating** webhooks : **modifient** l'objet (injecter un sidecar, des defaults, des labels).
- **Validating** webhooks : **acceptent ou rejettent** (sans modifier).
- Intégrés utiles : **PodSecurity** (niveaux `privileged`/`baseline`/`restricted` par namespace
  via labels), **ResourceQuota**, **LimitRange**.

```bash
kubectl get validatingwebhookconfigurations
kubectl get mutatingwebhookconfigurations
kubectl get resourcequota -A
```

---

# L'ordre compte : Mutating PUIS Validating

```
  AUTHN ─► AUTHZ ─► [ Mutating admission ] ─► [ Validating admission ] ─► etcd
                         (modifie)                  (valide la version finale)
```

> Logique : on **mute d'abord** (defaults, sidecars), **puis on valide** le résultat final.
> Valider avant de muter n'aurait pas de sens — on validerait un objet pas encore complet.

Nos cas concrets : ESO/opérateurs peuvent muter ; une `ResourceQuota` sur `workshop-<prenom>`
rejette un pod sans `requests`. (Kyverno = **à venir**, voir DAT Cluster §[à compléter par Thibaud].)

---

<!-- _class: lead -->

# ❓ Question lancée #2

**Dans quel ordre passent les admission controllers ?**

A) Validating, puis Mutating

B) Mutating, puis Validating

C) Dans l'ordre alphabétique des webhooks

*(On vote — l'intuition se trompe souvent ici.)*

---

# 🛠️ Exercice 2 — RBAC dans ton bac-à-sable  🟡 Bac-à-sable

**But** : créer un droit et le vérifier, dans `workshop-<ton-prenom>`.

1. Crée un `Role` `pod-reader` (lecture des pods) dans `workshop-<ton-prenom>`.
2. Lie-le à un ServiceAccount de test via un `RoleBinding`.
3. Vérifie avec `auth can-i ... --as=system:serviceaccount:...` que le SA peut **lire** mais
   **pas créer** de pods.

> Manifests fournis : `exercices/02/manifests/` · corrigé : `exercices/02/solutions.md` · ~13 min.

---

# ✅ Débrief 2 — les pièges

- **Réponse #2 : B — Mutating PUIS Validating.** Piège classique : on croit qu'on valide avant
  de toucher. Non : on mute (defaults, sidecars), **puis** on valide le résultat.
- `ResourceQuota` est une admission : un pod **sans `requests`** peut être **rejeté** à la
  création dans un namespace sous quota → message clair dans `kubectl apply`.
- Un webhook **`Fail`** dont le service est down peut **bloquer toutes les créations** d'un type
  d'objet → à connaître quand « plus rien ne se déploie » (lien section 8).

---

# Rotation des certificats & accès dans le temps

- Certs kubeadm = **1 an**. `kubeadm certs check-expiration` ; renouvellement section 8.
- Révoquer un accès = retirer le **binding** et/ou invalider le **cert/token**, pas « supprimer un user ».
- Tokens de ServiceAccount : préférer les **tokens projetés à durée de vie courte** (montés
  automatiquement) aux vieux secrets de SA permanents.

> En clair : un accès n'est jamais « pour toujours ». Le mainteneur sait **où** sont les bindings
> et **quand** expirent les certs.

---

# Pour aller plus loin

- RBAC, PodSecurity Admission, webhooks → doc officielle (`references.md`).
- Renouvellement des certs kubeadm → section 8 + `references.md`.
- DAT Cluster §[à compléter par Thibaud] — matrice RBAC DSI / MLOPS / devs, gestion des accès.

> Prochaine section : **Réseau, exposition & stockage** — du ClusterIP à l'ingress, et Longhorn.
