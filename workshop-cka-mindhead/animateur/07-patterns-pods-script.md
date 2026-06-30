# Script animateur — Section 07 : Patterns de pods

> Section **courte et compressible** (proche CKAD). Boucles taguées **[CŒUR]** / **[BONUS]**.
> Slides : `slides/07-patterns-pods.md`. Exos : `exercices/07/`.
> Si la journée a pris du retard : **c'est la première section à réduire** à 1 seule boucle.

---

## Boucle 1 — Lire un pod multi-conteneurs  [CŒUR] · ~22 min

### Concept (5 min) — slides « initContainers », « sidecars »

**Ce que tu dis** :
> « Un pod, c'est souvent plusieurs conteneurs. Les initContainers préparent (attendre une base,
> migrer) et doivent réussir avant l'appli. Les sidecars accompagnent (logs, proxy) pendant toute
> la vie du pod. Savoir les reconnaître, c'est savoir lire un pod qui bloque au démarrage. »

### Démo (6 min) — commandes EXACTES

```bash
kubectl -n homol-dev get pod <pod> \
  -o jsonpath='INIT: {.spec.initContainers[*].name}{"\n"}MAIN: {.spec.containers[*].name}{"\n"}'
kubectl -n homol-dev logs <pod> -c <init-name>
kubectl -n homol-dev logs <pod> -c <main-name>
kubectl -n homol-dev describe pod <pod> | sed -n '/Init Containers/,/Conditions/p'
```

### Question lancée #1 (2 min)

> « Pod en `Init:CrashLoopBackOff` — qu'est-ce qu'on sait déjà ? A) l'appli plante · B) un init
> échoue, l'appli n'a pas démarré · C) souci réseau du Service. »  **Bonne réponse : B.**

### Exo 1 (12 min) — `exercices/07` ex.1 · 🟢

### Débrief (3 min) — pièges

- `Init:*` = on est **avant** l'appli → logs du conteneur principal **vides/inutiles**.
- Toujours `logs -c <conteneur>` pour cibler le bon.
- Un init `wait-db` qui boucle → c'est la **dépendance** qui manque (remonter section 3), pas le code.

---

## Boucle 2 — Construire init + sidecar  [BONUS] · ~15 min

### Exo 2 (12 min) — `exercices/07` ex.2 · 🟡

Les binômes déploient `init-sidecar-demo.yaml` (reste `Init:0/1`), puis créent le Service `dep`
pour débloquer, et observent le sidecar démarrer.

### Débrief (3 min)

- Sidecar = initContainer `restartPolicy: Always` → démarre **avant** le principal et reste up.
- Important pour un proxy/agent : prêt **avant** que l'appli travaille.

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| 1 — Lire multi-conteneurs | CŒUR | 22 min | garder l'exo de lecture |
| 2 — Construire le pattern | BONUS | 15 min | **couper** : la lecture (boucle 1) suffit |

> Rappel calibrage global : cette section est la **soupape**. En cas de retard cumulé, la réduire
> à la seule boucle 1 (lecture) libère ~15 min pour la section 8 (incidents), plus précieuse.
