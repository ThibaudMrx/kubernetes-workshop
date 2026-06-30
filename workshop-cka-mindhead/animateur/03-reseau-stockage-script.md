# Script animateur — Section 03 : Réseau, exposition & stockage

> Boucles taguées **[CŒUR]** / **[BONUS]**. Slides : `slides/03-reseau-stockage.md`. Exos : `exercices/03/`.

---

## Boucle 1 — La chaîne d'exposition  [CŒUR] · ~28 min

### Concept (5 min) — slides « 4 types de Service », « MetalLB », « ingress-nginx »

**Ce que tu dis** :
> « Quand "l'appli répond pas", la cause est dans UNE couche d'une chaîne fixe : DNS → IP MetalLB
> → ingress-nginx → Service → endpoints → Pod. On apprend à la descendre, pas à deviner. »

### Démo (8 min) — commandes EXACTES (sur homologation)

```bash
kubectl get ingress -A | grep homologation
kubectl -n homol-dev describe ingress homologation
kubectl -n homol-dev get svc
kubectl -n homol-dev get endpoints <svc-cible>     # le point clé : non vide ?
kubectl -n ingress-nginx get svc                   # EXTERNAL-IP (MetalLB)
kubectl get ipaddresspool -n metallb-system
```

> Montre un `endpoints` non vide, puis explique : « si cette liste est vide → 502 ».

### Question lancée #1 (2 min)

> « 502 sur homologation, cause la plus probable ? A) MetalLB sans IP · B) Service sans endpoints ·
> C) DNS. »  **Bonne réponse : B.**

### Exo 1 (12 min) — `exercices/03` ex.1 · 🟢

### Débrief (3 min) — pièges

- 502 = backend KO (endpoints vides) ; 404 = règle Ingress ; timeout = DNS/MetalLB en amont.
- `get endpoints <svc>` vide = LE réflexe 502.
- DNS `*.dev-ia.headmind.com` → IP **de l'ingress MetalLB**, jamais un nœud en direct.

---

## Boucle 2 — Longhorn : nombre ≠ répartition  [CŒUR] · ~25 min

### Concept (5 min) — slides « Longhorn », « deux pièges vécus »

**Ce que tu dis** :
> « Pas de SAN : Longhorn réplique sur les disques des nœuds, et expose le volume au pod en
> iSCSI. Deux pièges qu'on a vécus : des replicas tous sur le même nœud (fausse redondance), et
> des sessions iSCSI orphelines après un crash — un état qui vit HORS de Kubernetes. »

### Démo (6 min) — commandes EXACTES

```bash
kubectl -n homol-dev get pvc
kubectl -n longhorn-system get volumes.longhorn.io
kubectl -n longhorn-system get replicas.longhorn.io -o wide   # colonne NODE
# (si SSH worker) montrer l'état hors-k8s :
sudo iscsiadm -m session
```

> Ouvre l'UI `longhorn.dev-ia.headmind.com` pour visualiser la répartition des replicas.

### Question lancée #2 (2 min)

> « 3 replicas mais PVC indispo à la perte d'un nœud ? A) bug Longhorn · B) 3 replicas sur le
> même nœud · C) mauvaise storageClass. »  **Bonne réponse : B.**

### Exo 2 (10 min) — `exercices/03` ex.2 · 🟢

### Débrief (3 min) — pièges + Calico

- Regarder la **répartition par nœud**, pas `numberOfReplicas`.
- Session iSCSI orpheline → volume `faulted`/`attaching` → `iscsiadm -m session` côté OS.
- **Incident Calico** : IPIP cassait le cross-subnet → on est en **VXLAN** (UDP, traverse les subnets).

---

## Boucle 3 — Exposer un service soi-même  [BONUS] · ~15 min

### Concept (2 min) — rappel labels/selector/readiness

### Exo 3 (12 min) — `exercices/03` ex.3 · 🟡

Les binômes déploient `manifests/demo-backend.yaml` dans leur ns et observent les endpoints.

### Débrief (3 min)

- 0 endpoint alors que le pod tourne → labels qui ne matchent pas le `selector`, ou
  readinessProbe pas encore verte.
- C'est exactement le mécanisme du 502 vu en boucle 1.

---

## Network Policies — mention rapide (2 min, pas d'exo)

```bash
kubectl get networkpolicy -A
```
> « Par défaut tout pod parle à tout pod. Une NetworkPolicy restreint, Calico l'applique.
> On approfondira plus tard, voir DAT §[à compléter]. »

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| 1 — Chaîne d'exposition | CŒUR | 28 min | garder l'exo (réflexe 502 = essentiel) |
| 2 — Longhorn | CŒUR | 25 min | garder Q2 + UI ; exo en démo si retard |
| 3 — Exposer soi-même | BONUS | 15 min | **couper** en priorité |
| NetworkPolicies | — | 2 min | mention orale seulement |
