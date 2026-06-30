<!-- Section 03 — Réseau, exposition & stockage. Pas de frontmatter (head dans 00). -->
<!-- _class: lead -->

# 03 — Réseau, exposition & stockage

Du `ClusterIP` à l'ingress, et Longhorn dessous

---

# Pourquoi cette section

« L'appli ne répond pas » = la question la plus fréquente. La réponse est presque toujours dans
**une couche** de cette chaîne :

```
 client ─► DNS *.dev-ia.headmind.com ─► MetalLB (IP L2) ─► ingress-nginx
        ─► Service (ClusterIP) ─► Pod ─► (et son volume Longhorn)
```

> Le mainteneur sait **descendre cette chaîne couche par couche** pour isoler où ça casse.

---

# Les 4 types de Service

| Type | Ce qu'il fait | Chez nous |
|------|---------------|-----------|
| **ClusterIP** | IP interne, accessible **dans** le cluster | défaut ; ex. `postgres.homol-dev.svc.cluster.local:5432` |
| **NodePort** | ouvre un port sur **chaque nœud** (30000-32767) | LLM H100 : `http://172.17.30.30:31000` |
| **LoadBalancer** | demande une IP externe → **MetalLB** la fournit | l'IP des ingress |
| **(Ingress)** | pas un Service : routage **L7** HTTP par hôte/chemin | `*.dev-ia.headmind.com` |

```bash
kubectl -n homol-dev get svc
kubectl -n homol-dev get endpoints postgres   # les pods réellement derrière le service
```

> DNS interne : `<svc>.<namespace>.svc.cluster.local`. Le namespace est dans le nom.

---

# MetalLB — le LoadBalancer en bare-metal

Pas de cloud → pas de LB managé. **MetalLB** donne des IP externes en **mode L2** :

- Un pool d'IP `[à compléter par Thibaud]` est annoncé en **ARP** sur le réseau local.
- Un `Service type: LoadBalancer` se voit attribuer une IP du pool ; **un nœud** « porte » l'IP
  (élu leader L2) et répond à l'ARP.

```bash
kubectl -n metallb-system get pods
kubectl get ipaddresspool -n metallb-system
kubectl get svc -A | grep LoadBalancer        # qui consomme une IP du pool ?
```

> Mode L2 = simple, mais **un seul nœud** porte l'IP à un instant T (pas de vrai load-balancing
> réseau ; le LB se fait au niveau Service/kube-proxy derrière).

---

# ingress-nginx — le routage L7

Une **IP LoadBalancer (MetalLB)** pointe sur le Service de `ingress-nginx`. Lui lit les objets
**`Ingress`** et route par **hôte** / **chemin** :

```bash
kubectl -n ingress-nginx get svc          # son IP externe (MetalLB)
kubectl get ingress -A                     # toutes les routes déclarées
kubectl -n homol-dev describe ingress homologation
```

Nos hôtes : `homologation.dev-ia.headmind.com`, `argocd.dev-ia.headmind.com`,
`bao.dev-ia.headmind.com`, `longhorn.dev-ia.headmind.com`.

> Chaîne complète : DNS → IP MetalLB → Service ingress-nginx → règle Ingress → Service appli → Pod.

---

<!-- _class: lead -->

# ❓ Question lancée #1

**`homologation.dev-ia.headmind.com` renvoie `502 Bad Gateway`. Le plus probable :**

A) MetalLB n'a pas donné d'IP à l'ingress

B) L'`Ingress` route vers un **Service sans endpoints** (pods down / mauvais sélecteur)

C) Le DNS ne résout pas

*(On vote. Réponse au débrief.)*

---

# 🛠️ Exercice 1 — Descendre la chaîne d'exposition  🟢 Read-only

**But** : suivre une requête de l'ingress jusqu'au pod, et savoir où elle casserait.

1. Pour `homologation.dev-ia.headmind.com` : retrouve l'`Ingress`, le Service visé, ses
   **endpoints**, et les pods derrière.
2. Identifie l'IP externe de `ingress-nginx` et le pool MetalLB d'où elle vient.
3. Dis, pour un `502` puis un `404` puis un timeout, **quelle couche** tu regardes en premier.

> Détail : `exercices/03/` ex.1 · ~12 min.

---

# ✅ Débrief 1 — les pièges

- **Réponse #1 : B.** Un `502` = nginx a trouvé la route mais **le backend ne répond pas** :
  Service sans `endpoints` (pods `NotReady` ou sélecteur qui ne matche aucun pod). `404` = pas de
  règle Ingress ; timeout/connexion refusée = DNS ou MetalLB.
- Réflexe : `kubectl get endpoints <svc>` **vide** = la cause la plus fréquente du 502.
- Piège DNS : `*.dev-ia.headmind.com` doit pointer sur l'**IP MetalLB de l'ingress**, pas sur un nœud.

---

# Longhorn — le stockage distribué

Pas de baie SAN : **Longhorn** fait du stockage répliqué par-dessus les disques des nœuds.

- Un **PVC** réclame un volume → Longhorn crée un **Volume** répliqué (N replicas sur N nœuds).
- Chaque replica est une copie ; l'**engine** expose le volume via **iSCSI** au pod qui le monte.
- UI : `longhorn.dev-ia.headmind.com`.

```bash
kubectl get pvc -A
kubectl -n longhorn-system get volumes.longhorn.io
kubectl -n longhorn-system get replicas.longhorn.io -o wide   # sur quels nœuds ?
```

---

# Longhorn — deux pièges vécus

**1. Replicas dupliqués sur un seul nœud** — « 3 replicas » mais tous sur la **même machine** :
fausse redondance. Si ce nœud tombe, le volume est perdu malgré le « 3 ».

```bash
# Vérifier la RÉPARTITION, pas juste le nombre
kubectl -n longhorn-system get replicas.longhorn.io -o wide | awk '{print $1, $7}'
```

**2. Session iSCSI orpheline** — après crash d'un nœud, une session iSCSI reste accrochée côté
OS → volume bloqué en `attaching`/`faulted`. L'état vit **hors de Kubernetes** :

```bash
# Sur le nœud concerné (SSH, démo animateur)
sudo iscsiadm -m session        # sessions iSCSI restantes
journalctl -u iscsid -n 50
```

> Leçon : « 3 replicas » ≠ « 3 nœuds », et le stockage a un état sur l'OS que `kubectl` ne voit pas.

---

<!-- _class: lead -->

# ❓ Question lancée #2

**Un volume Longhorn affiche `3 replicas` mais le PVC reste indisponible quand un nœud tombe.
La cause la plus probable :**

A) Longhorn est buggé, il faut le redémarrer

B) Les 3 replicas étaient **sur le même nœud** (anti-affinité non respectée)

C) Le PVC a une mauvaise `storageClass`

*(On vote.)*

---

# 🛠️ Exercice 2 — Auditer un volume Longhorn  🟢 Read-only

**But** : distinguer « nombre de replicas » et « répartition réelle ».

1. Choisis un PVC de `homol-dev`, remonte jusqu'au `Volume` Longhorn et ses `replicas`.
2. Vérifie sur **combien de nœuds distincts** les replicas sont posés.
3. Décris ce qui se passerait si le nœud portant le plus de replicas tombait.

> Détail : `exercices/03/` ex.2 · ~10 min.

---

# ✅ Débrief 2 — les pièges + Calico

- **Réponse #2 : B.** Le nombre de replicas ne garantit **rien** sans anti-affinité par nœud.
- **Incident Calico cross-subnet** : en mode **IPIP**, le trafic pod-à-pod cross-subnet était
  cassé → passage en **VXLAN** (encapsule en UDP, traverse les subnets). D'où notre choix VXLAN.

```bash
kubectl -n kube-system get pods -l k8s-app=calico-node -o wide
kubectl get ippools.crd.projectcalico.org -o yaml | grep -iE 'vxlan|ipip'
```

---

# Network Policies (mention rapide)

- Par défaut, **tout pod parle à tout pod** (pas d'isolation réseau).
- Une **`NetworkPolicy`** restreint ingress/egress par labels/namespace. **Calico les applique.**
- Chez nous : usage ciblé (isoler une base, un namespace sensible). Détail = hors périmètre du jour.

```bash
kubectl get networkpolicy -A
```

> À approfondir plus tard : segmenter `homol-*` et les namespaces plateforme. DAT §[à compléter].

---

# Pour aller plus loin

- Services & DNS · MetalLB L2 · ingress-nginx · Longhorn · NetworkPolicies → `references.md`.
- Incident Calico IPIP→VXLAN & iSCSI orphelin → `references.md` (journal des incidents).
- DAT Cluster §[à compléter par Thibaud] — plan d'adressage, pool MetalLB, storageClasses Longhorn.

> Prochaine section : **Déploiement & gestion applicative** — ArgoCD et le GitOps.
