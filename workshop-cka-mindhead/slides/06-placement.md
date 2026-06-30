<!-- Section 06 — Placement & isolation des charges. Pas de frontmatter (head dans 00). -->
<!-- _class: lead -->

# 06 — Placement & isolation des charges

Décider **où** un pod tourne — et où il ne tourne pas

---

# Pourquoi cette section

En dev, les workers sont banalisés. Mais **la prod (à venir) aura des nœuds spécialisés** par
brique (frontend/backend/database via taints), et on ajoute une **VM 4×H100** pour les LLM.

> Le mainteneur doit savoir **pourquoi un pod est `Pending`** (« aucun nœud ne le veut » vs « il
> ne veut aucun nœud ») et **comment réserver** des nœuds à une charge.

---

# Taints & tolerations — le videur et le tampon

- Un **taint** sur un nœud **repousse** les pods : « interdit, sauf invitation ».
- Une **toleration** sur un pod = l'invitation qui lui permet d'y aller (mais ne l'y **oblige** pas).

```
  Nœud GPU  ── taint nvidia.com/gpu=present:NoSchedule  (repousse tout le monde)
  Pod LLM   ── toleration nvidia.com/gpu=present        (accepté, pas forcé)
```

Effets de taint : `NoSchedule` (pas de nouveau pod), `PreferNoSchedule` (évite si possible),
`NoExecute` (**évince** aussi les pods déjà présents).

```bash
kubectl get nodes -o json | jq '.items[].spec.taints'   # qui est tainté ?
kubectl describe node <node> | sed -n '/Taints/p'
```

---

# Prod à venir : nœuds spécialisés par taint

| Brique | Taint prévu (prod) |
|--------|--------------------|
| frontend | `role=frontend:NoSchedule` |
| backend | `role=backend:NoSchedule` |
| database | `role=database:NoSchedule` |
| GPU / LLM | `nvidia.com/gpu=present:NoSchedule` |

- Le **taint** réserve le nœud (repousse les autres).
- La **toleration** seule ne suffit pas à *attirer* : elle autorise. Pour **forcer** un pod vers
  un type de nœud, il faut en plus une **nodeAffinity** (slide suivante).

---

# Affinity — attirer, là où la toleration ne fait qu'autoriser

- **toleration** = « j'ai le droit d'aller sur le nœud tainté ».
- **nodeAffinity** = « je **veux** ce type de nœud » (via ses **labels**).

> Pour épingler un LLM sur les H100 : **toleration** (passer le taint GPU) **+ nodeAffinity** (cibler
> le label GPU). L'un sans l'autre ne suffit pas.

```yaml
spec:
  tolerations:
    - key: nvidia.com/gpu
      operator: Equal
      value: present
      effect: NoSchedule
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
          - matchExpressions:
              - { key: nvidia.com/gpu.present, operator: In, values: ["true"] }
```

---

# Cas d'usage : un LLM sur les 4×H100

La VM GPU héberge phi / llama / embedding, exposés sur `http://172.17.30.30:31000`.

Pour qu'un déploiement LLM **atterrisse sur les H100 et nulle part ailleurs** :

1. **toleration** du taint `nvidia.com/gpu=present:NoSchedule` (franchir le videur).
2. **nodeAffinity** sur le label GPU (être attiré là).
3. **`resources.limits`** `nvidia.com/gpu: 1` (réclamer le GPU — compté par le device plugin).

```yaml
  resources:
    limits:
      nvidia.com/gpu: 1        # 1 des 4 H100
```

> ⚠️ Sans `limits: nvidia.com/gpu`, le pod ignore le GPU ; sans device plugin NVIDIA, la
> ressource n'existe pas (`[à compléter par Thibaud]` : état du plugin sur la VM).

---

<!-- _class: lead -->

# ❓ Question lancée #1

**Un pod LLM a la `toleration` du taint GPU mais **pas** de `nodeAffinity`. Où est-il schedulé ?**

A) Forcément sur un nœud GPU

B) **N'importe où** — la toleration autorise le nœud GPU mais ne l'y attire pas

C) Il reste `Pending`

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Lire le placement du cluster  🟢 Read-only

**But** : savoir lire taints, labels et tolerations pour expliquer un placement.

1. Liste les **taints** de chaque nœud du cluster (dev : probablement aucun, ou
   `[à compléter par Thibaud]`).
2. Trouve un pod plateforme avec des **tolerations larges** (ex. composants `kube-system`) et dis
   pourquoi il en a besoin.
3. Décris ce qu'il faudrait (toleration + affinity + limits) pour qu'un LLM atterrisse **sur les
   H100 uniquement**.

> Détail : `exercices/06/` ex.1 · ~12 min.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** La toleration **autorise**, elle n'**attire** pas. Sans nodeAffinity, le
  scheduler peut le poser **n'importe où** (y compris un nœud non-GPU) → gâchis ou échec applicatif.
- Couple gagnant : **taint** (réserve le nœud) + **toleration** (franchit) + **nodeAffinity**
  (attire) + **limits gpu** (réclame).
- `NoExecute` ≠ `NoSchedule` : `NoExecute` **évince** les pods déjà là (utile pour drainer).

---

# Priority Classes — qui survit à la pression

Quand un nœud manque de ressources, le scheduler **préempte** (évince) des pods de **priorité plus
basse** pour placer un pod plus prioritaire.

```bash
kubectl get priorityclasses
```

- Les composants critiques (`system-cluster-critical`, `system-node-critical`) sont déjà
  hautement prioritaires — d'où leur survie quand un nœud sature.
- Pour nos charges : une PriorityClass dédiée garantit qu'un LLM ou une base passe **avant** un
  job batch en cas de contention (`[à compléter par Thibaud]` : PriorityClasses définies chez nous).

> Réflexe diag : un pod important évincé (`Preempted`) → regarder les **priorités relatives**.

---

# DaemonSets — un pod par nœud

Un **DaemonSet** garantit **une copie du pod sur chaque nœud** (ou chaque nœud matchant un
sélecteur). C'est le modèle des **briques d'infrastructure** :

| DaemonSet | Rôle |
|-----------|------|
| `calico-node` | le CNI sur chaque nœud |
| `kube-proxy` | règles Services sur chaque nœud |
| `longhorn` (engine/manager) | le stockage sur chaque nœud |
| `csi`/`metallb-speaker` | annonces L2 / CSI sur chaque nœud |

```bash
kubectl get daemonset -A
kubectl -n kube-system get pods -l k8s-app=calico-node -o wide   # 1 par nœud
```

> Un DaemonSet **tolère** souvent tous les taints (pour être vraiment partout) → d'où des
> tolerations larges sur les composants système.

---

<!-- _class: lead -->

# ❓ Question lancée #2

**Tu ajoutes un nouveau worker au cluster. Sans rien faire d'autre, qu'arrive-t-il à
`calico-node` et `kube-proxy` sur ce nœud ?**

A) Rien : il faut les déployer à la main

B) Le **DaemonSet** y place automatiquement une copie

C) Seulement après un redémarrage du control plane

*(On vote.)*

---

# 🛠️ Exercice 2 — DaemonSets & priorités  🟢 Read-only

**But** : reconnaître les charges « 1 par nœud » et lire les priorités.

1. Liste les DaemonSets du cluster et vérifie pour `calico-node` qu'il y a **bien 1 pod par nœud**.
2. Trouve les **tolerations** de `calico-node` : pourquoi sont-elles larges ?
3. Liste les `PriorityClasses` et dis lesquelles protègent les composants critiques.

> Détail : `exercices/06/` ex.2 · ~10 min.

---

# ✅ Débrief 2 — les pièges

- **Réponse #2 : B.** Le DaemonSet réconcilie : tout nouveau nœud reçoit automatiquement sa copie
  (sauf si un taint non toléré l'en empêche — d'où les tolerations larges des composants système).
- `Pending` d'un DaemonSet sur un nœud précis = souvent un **taint non toléré** sur ce nœud.
- PriorityClass : sans elle, en contention, c'est l'ordre « au petit bonheur » qui décide qui
  meurt. Avec, on **choisit** qui survit.

---

# Pour aller plus loin

- Taints/tolerations · affinity · priorités · DaemonSets → `references.md`.
- Device plugin NVIDIA & exploitation des H100 → DAT Cluster §[à compléter par Thibaud].
- Plan des taints prod (frontend/backend/database) → DAT Cluster §[à compléter par Thibaud].

> Prochaine section : **Patterns de pods** — initContainers & sidecars.
