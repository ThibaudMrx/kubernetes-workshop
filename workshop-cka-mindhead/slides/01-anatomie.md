<!-- Section 01 — Anatomie du cluster. Pas de frontmatter : le head du deck est dans 00. -->
<!-- _class: lead -->

# 01 — Anatomie du cluster

Savoir **où** sont les pièces avant de chercher la panne

---

# Pourquoi cette section

Quand un pod ne démarre pas, la cause peut être dans le **scheduler**, le **kubelet**,
**containerd**, l'**admission**, le **réseau**…

> Connaître l'anatomie = savoir **quel composant interroger** au lieu de deviner.

On reste **en lecture seule** toute la section (🟢). On ouvre le capot, on ne répare rien.

---

# Vue d'ensemble : control plane vs workers

```
        CONTROL PLANE (master kubeadm)                   WORKERS
 ┌─────────────────────────────────────────┐   ┌──────────────────────────┐
 │  kube-apiserver  ← seule porte (6443)    │   │  kubelet                 │
 │  etcd            ← l'état, la vérité      │◄──┤  kube-proxy              │
 │  kube-scheduler  ← où placer les pods     │   │  containerd  (CRI)       │
 │  kube-controller-manager ← réconcilie     │   │  + Calico / Longhorn /   │
 └─────────────────────────────────────────┘   │    kube-proxy (DaemonSets)│
                                                 └──────────────────────────┘
```

Tout le monde — `kubectl`, ArgoCD, le kubelet — parle à l'**apiserver**. Jamais à etcd directement.

---

# Control plane — les 4 composants

| Composant | Rôle | Si KO… |
|-----------|------|--------|
| **kube-apiserver** | porte unique (REST 6443), authn/authz/admission | plus de `kubectl`, plus de sync ArgoCD |
| **etcd** | base clé-valeur, état désiré + réel | perte etcd = perte du cluster |
| **kube-scheduler** | place les pods `Pending` | nouveaux pods bloqués `Pending` |
| **kube-controller-manager** | boucles de réconciliation | Deployments ne se réparent plus |

Sur kubeadm, ces 4 sont des **static pods** : manifests sur le master dans
`/etc/kubernetes/manifests/`.

---

# Workers — kubelet, kube-proxy, containerd

- **kubelet** — agent du nœud. Reçoit les PodSpecs, pilote containerd, remonte l'état.
  **C'est lui qui rend un nœud `Ready`.**
- **kube-proxy** — programme iptables/IPVS pour les **Services**.
- **containerd** — le **runtime** (CRI) qui exécute réellement les conteneurs.

### containerd, pas Docker

- Pas de `docker ps` sur les nœuds → **`crictl ps`**, `crictl images`.
- Dockershim retiré depuis k8s 1.24 ; Kubernetes parle au CRI. Les **images OCI** sont identiques.

---

# kubeadm — provisioning ET maintenance

`kubeadm` a monté le cluster **et** sert à le maintenir :

- Static pods du control plane → `/etc/kubernetes/manifests/`
- kubeconfig des composants → `/etc/kubernetes/*.conf`
- **Certificats** → `/etc/kubernetes/pki/` — ⚠️ durée de vie **1 an** (incident vécu : expiration)

```bash
kubeadm certs check-expiration     # échéances — à surveiller
```

> La rotation des certs et les upgrades = section 8.

---

<!-- _class: lead -->

# ❓ Question lancée #1

**Sur notre cluster kubeadm, où vit le manifest du `kube-apiserver` ?**

A) Dans etcd, comme toutes les ressources

B) Dans un fichier `/etc/kubernetes/manifests/` sur le master, lu par le kubelet

C) Dans un Deployment du namespace `kube-system`

*(On vote à main levée. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Cartographier le control plane  🟢 Read-only

**But** : localiser les 4 composants et comprendre comment ils tournent.

1. Lister les pods du control plane et le nœud qui les héberge.
2. Trouver le static pod de l'apiserver et l'argument qui fixe le port `6443`.
3. Repérer un nœud `NotReady` éventuel et le composant responsable de cet état.

> Détail + commandes attendues : `exercices/01-anatomie/` · ~10 min, en binôme.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** Static pods = fichiers sur le nœud, pilotés par le **kubelet**, pas par
  le scheduler. Ils apparaissent dans l'API en lecture, mais leur source est le fichier.
- `Ready`/`NotReady` d'un nœud = **kubelet**, pas l'apiserver. Un nœud `NotReady` avec un
  apiserver sain → regarder `journalctl -u kubelet` sur CE nœud.
- Piège classique : « l'apiserver est down » alors que c'est **le réseau vers 6443** (section 3).

---

# Modèle d'API : ressources, groupes, versions

Tout est une **ressource** servie par l'apiserver, identifiée par `apiVersion` + `kind` :

```yaml
apiVersion: apps/v1     # groupe "apps", version "v1"
kind: Deployment
```

- **Core** (`v1`) : Pod, Service, ConfigMap, Secret, Namespace (pas de `/`).
- **Groupes nommés** : `apps/v1`, `networking.k8s.io/v1`, `rbac.authorization.k8s.io/v1`…
- **Versions** : `v1` stable · `v1beta1` / `v1alpha1` instables (peuvent **disparaître** à l'upgrade).

---

# CRD — comment Kubernetes s'étend

Une **CustomResourceDefinition** ajoute des `kind`. C'est ainsi que **nos opérateurs** se branchent :

| Opérateur | CRD (exemples) |
|-----------|----------------|
| ArgoCD | `Application`, `ApplicationSet`, `AppProject` |
| Longhorn | `Volume`, `Replica`, `Engine` (`longhorn.io`) |
| External Secrets | `ExternalSecret`, `ClusterSecretStore` |
| Calico | `IPPool`, `FelixConfiguration` |
| MetalLB | `IPAddressPool`, `L2Advertisement` |

> Une CRD se manipule **comme** une ressource native : `get`, `describe`, `explain`, RBAC.

---

# Découverte : `api-resources` & `explain`

Les deux réflexes face à une ressource inconnue :

```bash
kubectl api-resources                 # ça existe sous quel nom / groupe ?
kubectl api-resources | grep argoproj # filtrer un groupe
kubectl explain externalsecret.spec --recursive   # quels champs, que veulent-ils dire ?
```

- `api-resources` → **« quel nom, quel groupe, namespaced ou pas ? »**
- `explain` → **« quels champs puis-je écrire ? »** (la doc, sans quitter le terminal)

---

<!-- _class: lead -->

# ❓ Question lancée #2

**`kubectl explain` va chercher le schéma de la ressource… où ?**

A) Dans une base de doc embarquée dans le binaire `kubectl`

B) Auprès de l'**apiserver** (OpenAPI), donc il connaît aussi nos **CRD**

C) Sur internet (kubernetes.io)

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 2 — Découverte d'API & CRD  🟢 Read-only

**But** : utiliser l'API pour répondre seul, sans Google.

1. Lister toutes les ressources du groupe `longhorn.io` et dire lesquelles sont *namespaced*.
2. Avec `explain`, trouver le champ qui fixe le **nombre de replicas** d'un `Volume` Longhorn.
3. Compter les `Application` ArgoCD dans `ops` et identifier le groupe d'API qui les sert.

> Détail + corrigé : `exercices/01-anatomie/` · ~12 min.

---

# ✅ Débrief 2 — les pièges

- **Réponse #2 : B.** `explain` interroge l'**OpenAPI de l'apiserver** → il documente aussi nos
  CRD (Longhorn, ESO…). C'est pour ça qu'il connaît `externalsecret.spec`.
- Conséquence upgrade : une API `beta` retirée **casse** `explain` ET les manifests qui l'utilisent.
- Piège : `kubectl get volumes` est ambigu → préciser le groupe : `kubectl get volumes.longhorn.io`.

---

# Pour aller plus loin

- Static pods & control plane kubeadm · CRI/containerd & `crictl` → `references.md`.
- Versionning d'API & dépréciations → à relire **avant chaque upgrade** (section 8).
- DAT Cluster §[à compléter par Thibaud] — topologie nœuds & provisioning kubeadm.

> Prochaine section : **Sécurité & contrôle d'accès** — qui a le droit de parler à la porte 6443.
