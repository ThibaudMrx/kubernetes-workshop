# Exercices — Section 02 : Sécurité & contrôle d'accès

> Compagnon détaillé de `slides/02-securite.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).

Manifests fournis dans `manifests/` :
- `workshop-rbac-setup.yaml` — RBAC du workshop (support pédagogique, **déjà appliqué en amont**).
- `pod-reader-role.yaml` — SA + Role + RoleBinding pour l'exo 2.
- `resourcequota-demo.yaml` — ResourceQuota pour la démo admission de l'exo 3.
- `tls-secret.yaml` — Pointe vers le certificat *.dev-ia.headmind.com pour deployer en HTTPS.
- `registry-pull-secret.yaml` — Pointe vers les credentials qui permettent de telecharger des images depuis le repo headmind.

---

## Exercice 1 — Lire son identité & ses droits  🟢

**Objectif** : répondre à « qu'est-ce que je peux faire, et en tant que qui ? ».

0. Regarde %USERPROFILE%/.kube dans windows 
1. Affiche ton identité vue par l'apiserver et ton contexte courant (cluster 6443, user, ns).
2. Liste tes droits dans `homol-dev`, puis dans `workshop-<ton-prenom>`. Compare.
3. Reproduis le cas d'un **dev** (matrice RBAC HeadMind) : peut-il `delete` un pod dans
   `homol-dev` ? Peut-il `get logs` ? Utilise `--as` / `--as-group`.

**Question de compréhension** : pourquoi peut-on tester les droits d'un autre utilisateur sans
risque, même sur un namespace de prod ?



---

## Exercice 2 — RBAC dans ton bac-à-sable  🟡

**Objectif** : accorder un droit précis et le vérifier.

> Édite d'abord `manifests/pod-reader-role.yaml` : remplace `workshop-<prenom>` par TON namespace.

1. Applique le manifest (crée le SA `test-reader`, le `Role` `pod-reader`, le `RoleBinding`).
2. Vérifie que le SA peut **lister** les pods mais **pas en créer** :
   - `kubectl auth can-i list pods --as=system:serviceaccount:workshop-<prenom>:test-reader -n workshop-<prenom>`
   - même chose avec `create` → doit répondre `no`.
3. Modifie le `Role` pour autoriser aussi `get` sur `pods/log`, ré-applique, re-teste.

**Question de compréhension** : si tu n'avais créé **aucune** règle pour `create`, le SA est-il
« explicitement interdit » de créer, ou simplement « non autorisé » ? Quelle différence ?

---

## Exercice 3 — L'admission qui rejette  🟡

**Objectif** : voir un admission controller refuser une création.

> Démo possible en duo avec l'animateur. Tout dans `workshop-<ton-prenom>`.

1. Applique `manifests/resourcequota-demo.yaml` (adapté à ton namespace).
2. Essaie de créer un pod **sans** `requests`/`limits` → observe le **rejet** et lis le message.
3. Crée le même pod **avec** `requests`/`limits` → il passe.
4. Liste les webhooks d'admission du cluster (`validating` et `mutating`) et repère un opérateur
   connu (ESO, ingress-nginx…).

**Question de compréhension** : à quel **moment** ce rejet a-t-il lieu — avant ou après que
l'objet soit écrit dans etcd ? Et un webhook Mutating aurait-il pu « réparer » le pod à la place ?
