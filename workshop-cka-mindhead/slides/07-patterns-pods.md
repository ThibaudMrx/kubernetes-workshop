<!-- Section 07 — Patterns de pods. Pas de frontmatter (head dans 00). -->
<!-- _class: lead -->

# 07 — Patterns de pods

initContainers & sidecars : plusieurs conteneurs, un pod

---

# Pourquoi cette section

Un pod n'a pas qu'un conteneur. Deux patterns reviennent partout dans MindHead, et les
**reconnaître** aide à diagnostiquer un pod qui « bloque au démarrage » ou « a un conteneur en
plus qu'on ne comprend pas ».

> Section courte : on reste sur le **pourquoi** et le **comment le lire**, pas la théorie CKAD.

---

# initContainers — préparer avant de démarrer

- S'exécutent **avant** les conteneurs applicatifs, **séquentiellement**, et doivent **réussir**.
- Si un initContainer échoue → le pod **reste bloqué** en `Init:Error` / `Init:CrashLoopBackOff`
  et l'appli **ne démarre jamais**.

```
  Pod ──► [init-1] ──► [init-2] ──► [conteneurs applicatifs]
            migrate     wait-db        backend
```

Cas d'usage MindHead :
- **attendre une dépendance** : init qui boucle sur `postgres.homol-dev.svc.cluster.local:5432`.
- **migrations de schéma** avant de lancer le backend.
- **pré-remplir un volume** partagé (config, certificats).

---

# sidecars — accompagner pendant toute la vie du pod

- Un conteneur qui tourne **à côté** de l'appli, **pendant toute sa vie**, partage **réseau
  (localhost)** et **volumes**.
- Modélisé proprement depuis k8s récent comme un **initContainer avec `restartPolicy: Always`**
  (il démarre tôt et reste up).

Cas d'usage MindHead :
- **collecte de logs** / agent.
- **proxy / mTLS** vers une dépendance.
- **rafraîchissement de secret** monté en volume (lien ESO, section 5).

```bash
kubectl -n homol-dev get pod <pod> -o jsonpath='{.spec.containers[*].name}'
kubectl -n homol-dev logs <pod> -c <nom-conteneur>   # cibler LE conteneur
```

---

<!-- _class: lead -->

# ❓ Question lancée #1

**Un pod de `homol-dev` reste en `Init:CrashLoopBackOff`. Que sait-on déjà ?**

A) L'appli plante au démarrage

B) Un **initContainer** échoue → l'appli **n'a pas encore démarré du tout**

C) C'est un problème réseau du Service

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Lire un pod multi-conteneurs  🟢 Read-only

**But** : naviguer entre initContainers, sidecars et conteneur principal.

1. Pour un pod de `homol-dev`, liste ses **initContainers** et ses **containers**.
2. Cible les logs d'**un** conteneur précis (`-c`) — initContainer puis principal.
3. Sur un pod `Init:*`, dis **lequel** des initContainers bloque et **pourquoi** (events + logs).

> Détail : `exercices/07/` ex.1 · ~12 min.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** `Init:*` = on est **avant** l'appli. Inutile de chercher dans les logs du
  conteneur principal : il n'a **jamais démarré**. On lit les logs de **l'initContainer** fautif.
- Réflexe : `kubectl logs <pod> -c <init>` (sans `-c`, on cible le mauvais conteneur).
- Un init `wait-db` qui boucle → la dépendance (Postgres) n'est pas joignable : on remonte la
  chaîne réseau (section 3), pas le code de l'appli.

---

# 🛠️ Exercice 2 (BONUS) — Construire le pattern soi-même  🟡 Bac-à-sable

**But** : voir un initContainer bloquant, puis débloquant.

> Dans `workshop-<ton-prenom>`. Manifest `manifests/init-sidecar-demo.yaml`.

1. Déploie un pod avec un initContainer qui **attend** un Service inexistant → il reste `Init:*`.
2. Crée le Service attendu → l'init réussit, l'appli démarre, le **sidecar** se lance.
3. Lis successivement les logs de l'init, du sidecar, du principal.

> Détail : `exercices/07/` ex.2 · ~12 min.

---

# Pour aller plus loin

- initContainers & sidecar containers (restartPolicy: Always) → `references.md`.
- Cas MindHead (wait-db, migrations, agent de logs) → DAT Cluster §[à compléter par Thibaud].

> Prochaine section : **Exploitation au quotidien** — logs, maintenance, et les incidents vécus.
