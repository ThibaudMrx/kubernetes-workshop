<!-- Section 05 — Secrets. Pas de frontmatter (head dans 00). -->
<!-- _class: lead -->

# 05 — Secrets

OpenBao, External Secrets, et le réflexe **unseal**

---

# Pourquoi cette section

Les mots de passe (Postgres, registry, API) **ne sont pas dans Git** ni en dur dans les
manifests. Ils vivent dans **OpenBao** et sont injectés dans le cluster par **External Secrets
Operator (ESO)**.

> Le scénario qui fait mal : **OpenBao redémarre → il est scellé → les secrets ne se
> synchronisent plus → les applis ne démarrent plus.** Savoir **unseal** = la compétence n°1 ici.

---

# La chaîne du secret

```
  OpenBao (chiffré, scellé au repos)
     │  contient  dev/homologation/postgres = { username, password }
     ▼
  ESO : SecretStore + ExternalSecret  ──lit──► OpenBao
     ▼  écrit
  Secret Kubernetes natif (homol-dev/postgres-credentials)
     ▼  monté par
  Pod applicatif (env / volume)
```

- **`SecretStore` / `ClusterSecretStore`** : *comment* ESO se connecte à OpenBao (URL, auth).
- **`ExternalSecret`** : *quel* chemin OpenBao → *quel* Secret k8s produire.

---

# OpenBao côté Kubernetes

OpenBao tourne dans le namespace **`openbao`** ; UI sur `bao.dev-ia.headmind.com`.

```bash
kubectl -n openbao get pods                 # le pod bao : Running mais peut être SEALED
kubectl -n openbao get statefulset
# État seal/unseal (depuis un pod ou avec le CLI bao pointé sur l'instance)
kubectl -n openbao exec -it <bao-pod> -- bao status
```

`bao status` — les champs qui comptent :
- **`Sealed: true/false`** — scellé = inutilisable
- **`Total Shares` / `Threshold`** — le partage Shamir (`[à compléter par Thibaud]`, ex. 5 / 3)

---

# Pourquoi OpenBao est « scellé »

- Au repos, OpenBao **chiffre tout** avec une clé maître qu'il **ne garde pas en clair**.
- Au démarrage (ou après un restart de pod / reboot de nœud), il est **`Sealed`** : il a les
  données chiffrées mais **pas** la clé pour les déchiffrer.
- **Unseal** = fournir assez de **parts Shamir** (seuil) pour reconstituer la clé maître en
  mémoire. Tant que le seuil n'est pas atteint → tout reste verrouillé.

> C'est un choix de **sécurité** : un pod volé / un disque volé ne donne rien sans les parts.

---

# 🔧 Procédure d'unseal (le cœur de la section)

Quand `bao status` affiche `Sealed: true` :

```bash
# Depuis le pod OpenBao (ou CLI bao pointé sur l'instance) :
kubectl -n openbao exec -it <bao-pod> -- bao status        # confirmer Sealed: true

# Fournir les parts une par une, jusqu'au seuil (ex. 3 sur 5) :
kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # invite à saisir la part 1
kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # part 2
kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # part 3  → Sealed: false

kubectl -n openbao exec -it <bao-pod> -- bao status            # vérifier Sealed: false
```

> ⚠️ Les **parts Shamir** sont détenues par `[à compléter par Thibaud]` (qui a quelle part).
> Personne ne les a toutes : il faut **plusieurs personnes** pour unseal. C'est voulu.

---

<!-- _class: lead -->

# ❓ Question lancée #1

**Après le reboot d'un nœud, le pod OpenBao est `Running` mais les applis de `homol-dev` ne
démarrent plus (secrets manquants). Cause la plus probable ?**

A) ESO est cassé, il faut le réinstaller

B) OpenBao est `Running` mais **scellé** → il faut l'**unseal**

C) Les `ExternalSecret` ont été supprimés

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Diagnostiquer la chaîne du secret  🟢 Read-only

**But** : remonter d'un « secret manquant » jusqu'à sa source.

1. Vérifie l'état d'OpenBao (`bao status`) : scellé ou non ? quel seuil ?
2. Pour `homol-dev`, trouve l'`ExternalSecret` `postgres`, le `SecretStore` utilisé, et le
   chemin OpenBao (`dev/homologation/postgres`).
3. Vérifie que le **Secret k8s** résultant existe et que l'`ExternalSecret` est `SecretSynced`.

> Détail : `exercices/05/` ex.1 · ~12 min.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** `Running ≠ Unsealed`. Le pod tourne, mais scellé il ne sert rien. Le
  réflexe : `bao status` → si `Sealed: true`, **unseal**. (Incident vécu : re-sealed après restart.)
- ESO ne « fabrique » pas les secrets : il **copie** depuis OpenBao. Si la source est scellée,
  l'`ExternalSecret` passe en erreur `SecretSyncedError`.
- Piège : recréer le Secret k8s à la main « débloque » l'appli 5 min… jusqu'au prochain refresh
  ESO qui le réécrase (ou échoue). On répare **la source**, pas la copie.

---

# Rotation des credentials

- Changer un mot de passe = le changer **dans OpenBao** (au chemin, ex. `dev/homologation/postgres`).
- ESO **resynchronise** le Secret k8s selon son `refreshInterval` → les pods le relisent
  (selon montage : redémarrage du pod parfois nécessaire pour relire un env).
- On **ne modifie jamais** le Secret k8s à la main : il serait réécrasé au prochain sync.

```bash
kubectl -n homol-dev get externalsecret postgres -o jsonpath='{.spec.refreshInterval}{"\n"}'
kubectl -n homol-dev describe externalsecret postgres   # dernière synchro, erreurs
```

> La rotation est une opération **OpenBao**, pas **kubectl**. ESO fait le pont.

---

<!-- _class: lead -->

# ❓ Question lancée #2

**On doit changer le mot de passe Postgres de `homol-dev`. On modifie… ?**

A) Le `Secret` Kubernetes `postgres-credentials` directement

B) La valeur **dans OpenBao** (`dev/homologation/postgres`) ; ESO resynchronise

C) Le `values.yaml` de l'appli dans Git

*(On vote.)*

---

# 🛠️ Exercice 2 — Lire une rotation (sans la faire)  🟢 Read-only

**But** : savoir où une rotation s'opère et comment vérifier qu'elle a pris.

1. Trouve le `refreshInterval` de l'`ExternalSecret` `postgres` de `homol-dev`.
2. Lis la date de **dernière synchronisation** et l'état (`SecretSynced` / erreur).
3. Décris la procédure complète d'une rotation (où on change la valeur, quoi vérifier, si un
   restart de pod est nécessaire).

> Détail : `exercices/05/` ex.2 · ~10 min.

---

# ✅ Débrief 2 — les pièges

- **Réponse #2 : B.** La vérité du secret est dans **OpenBao**. ESO propage. Modifier le Secret
  k8s (A) est éphémère ; changer Git (C) ne change pas un secret (il n'y est pas).
- `refreshInterval` trop long = rotation lente à se propager ; trop court = charge inutile sur Bao.
- Selon le montage (env vs volume projeté), il faut parfois **redémarrer le pod** pour relire la
  nouvelle valeur — un Secret monté en **volume** se met à jour, un **env** non.

---

# Pour aller plus loin

- OpenBao seal/unseal · External Secrets Operator → `references.md`.
- Détenteurs des parts Shamir & procédure d'unseal complète → DAT Cluster §[à compléter par Thibaud].
- Incident « OpenBao re-sealed après restart » → `references.md` (journal des incidents).

> Prochaine section : **Placement & isolation** — taints, affinity, et les 4×H100 pour les LLM.
