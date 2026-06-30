# Script animateur — Section 06 : Placement & isolation des charges

> Boucles taguées **[CŒUR]** / **[BONUS]**. Slides : `slides/06-placement.md`. Exos : `exercices/06/`.
> ⚠️ On ne **taint pas** les vrais nœuds. Les taints se **lisent** ; l'affinity se **simule** dans
> les namespaces `workshop-*` avec des labels de nœud existants.

---

## Boucle 1 — Taints, tolerations, affinity, GPU  [CŒUR] · ~28 min

### Concept (6 min) — slides « videur/tampon », « nœuds spécialisés », « affinity », « LLM sur H100 »

**Ce que tu dis** :
> « Le taint, c'est le videur du nœud : interdit sauf invitation. La toleration, c'est l'invitation
> — mais elle n'oblige à rien. Pour qu'un LLM aille SUR les H100 et nulle part ailleurs, il faut
> trois choses : la toleration (franchir), la nodeAffinity (être attiré), et `limits gpu`
> (réclamer le GPU). »

### Démo (8 min) — commandes EXACTES

```bash
kubectl get nodes -o json | jq '.items[] | {name:.metadata.name, taints:.spec.taints}'
kubectl get nodes --show-labels
kubectl -n kube-system get ds calico-node -o jsonpath='{.spec.template.spec.tolerations}' | jq
# Montrer un pod Pending et lire la cause :
kubectl describe pod <un-pod-pending-si-dispo> | sed -n '/Events/,$p'
```

### Question lancée #1 (2 min)

> « Pod LLM avec toleration GPU mais SANS nodeAffinity → où ? A) forcément GPU · B) n'importe où ·
> C) Pending. »  **Bonne réponse : B.** (Le piège : on croit que tolérer = être attiré.)

### Exo 1 (12 min) — `exercices/06` ex.1 · 🟢

### Débrief (3 min) — pièges

- Toleration **autorise**, nodeAffinity **attire**. Il faut les deux + `limits gpu` + le taint côté nœud.
- `NoExecute` évince les pods déjà présents (≠ `NoSchedule`).
- Sans device plugin NVIDIA, `nvidia.com/gpu` **n'existe pas** comme ressource.

---

## Boucle 2 — DaemonSets & PriorityClasses  [CŒUR] · ~20 min

### Concept (4 min) — slides « DaemonSets », « Priority Classes »

**Ce que tu dis** :
> « Nos briques d'infra — Calico, kube-proxy, Longhorn, MetalLB-speaker — sont des DaemonSets :
> un pod par nœud, automatiquement. Et quand un nœud sature, ce sont les PriorityClasses qui
> décident qui survit. »

### Démo (5 min)

```bash
kubectl get daemonset -A
kubectl -n kube-system get ds calico-node       # DESIRED == nb de nœuds
kubectl get nodes --no-headers | wc -l
kubectl get priorityclasses
```

### Question lancée #2 (2 min)

> « Nouveau worker ajouté : qu'arrive-t-il à calico-node / kube-proxy dessus ? A) rien, à
> déployer · B) le DaemonSet en place une copie auto · C) après reboot control plane. »
> **Bonne réponse : B.**

### Exo 2 (10 min) — `exercices/06` ex.2 · 🟢

### Débrief (3 min) — pièges

- DaemonSet réconcilie tout nouveau nœud (sauf taint non toléré → tolerations larges).
- DaemonSet `Pending` sur un seul nœud = taint non toléré sur ce nœud.
- Sans PriorityClass, la contention évince « au hasard » ; avec, on choisit.

---

## Boucle 3 — nodeAffinity en live  [BONUS] · ~12 min

### Exo 3 (10 min) — `exercices/06` ex.3 · 🟡

Les binômes placent un pod via affinity sur un label existant, puis cassent l'affinity pour le
voir `Pending` et lire `FailedScheduling`.

### Débrief (2 min)

- `FailedScheduling` distingue : affinity / taint / ressources. Outil n°1 du « pourquoi Pending ».

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| 1 — Taints/affinity/GPU | CŒUR | 28 min | garder Q1 (contre-intuitive) + l'exo lecture |
| 2 — DaemonSets/Priority | CŒUR | 20 min | théorie + démo ; exo en lecture rapide |
| 3 — nodeAffinity live | BONUS | 12 min | **couper** : la démo de la boucle 1 suffit |
