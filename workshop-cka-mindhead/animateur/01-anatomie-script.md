# Script animateur — Section 00 (Posture) + 01 (Anatomie)

> Déroulé boucle par boucle. Chaque boucle est taguée **[CŒUR]** (à faire) ou **[BONUS]** (si le
> temps). Les commandes sont à taper telles quelles (adapter `<master>`, `<node>`, `<pod>`).
> Slides correspondantes : `slides/00-posture-mainteneur.md` et `slides/01-anatomie.md`.

---

## Amorce — Section 0 : Posture du mainteneur  [CŒUR] · ~12 min

*(Pas d'exo : c'est l'ouverture de la journée. Slides 00.)*

**Ce que tu dis pour introduire** :
> « Aujourd'hui on ne cherche pas à tout savoir faire. On cherche à savoir **quoi regarder et
> où**. La règle du jour : on observe avant d'agir. On est sur le vrai cluster dev/staging,
> il n'y a aucune démo client en cours — on peut casser dans nos namespaces `workshop-<prenom>`,
> mais on ne touche pas aux namespaces plateforme. »

**Démo live — le tour du matin** (tape en direct, commente chaque sortie) :

```bash
kubectl get nodes -o wide
kubectl get pods -A | grep -vE 'Running|Completed'
kubectl get events -A --sort-by=.lastTimestamp | tail -30
```

Pointe la **hiérarchie de diagnostic** (Pod → Workload → Node → Cluster) : « 80% des incidents
s'arrêtent à la marche 1-2. Si on descend au niveau Cluster, c'est rare et sérieux. »

**Transition** : « Pour savoir *où* sont ces niveaux, on ouvre le capot. »

---

## Boucle 1 — Control plane & workers  [CŒUR] · ~25 min

### Concept (4 min) — slides « Vue d'ensemble », « Control plane », « Workers », « kubeadm »

**Ce que tu dis** :
> « Tout passe par une seule porte : l'**apiserver**, port 6443. etcd c'est la vérité, le
> scheduler place, le controller-manager répare. Sur les workers, le kubelet pilote
> **containerd** — pas Docker. Et tout ça, kubeadm l'a posé en **static pods**. »

### Démo (6 min) — commandes EXACTES

```bash
# Les 4 composants du control plane et leur nœud
kubectl get pods -n kube-system -o wide \
  | grep -E 'kube-apiserver|etcd|kube-scheduler|kube-controller-manager'

# La signature "static pod" : le nom finit par le nom du nœud
kubectl -n kube-system get pod kube-apiserver-<master> \
  -o jsonpath='{.spec.containers[0].command}' | tr ',' '\n' | grep -i secure-port

# Échéance des certificats kubeadm (incident vécu : expiration à 1 an)
# (sur le master, en SSH — montre la sortie)
sudo kubeadm certs check-expiration
```

> Si accès SSH master : montre `ls /etc/kubernetes/manifests/` et
> `ls /etc/kubernetes/pki/` pour matérialiser « le fichier est la source de vérité ».

### Question lancée #1 (2 min)

> « Où vit le manifest du `kube-apiserver` ? A) dans etcd · B) un fichier sur le master lu par
> le kubelet · C) un Deployment de kube-system. »

**Bonne réponse : B.** Laisse voter avant de révéler (révélation au débrief).

### Exo 1 (10 min) — `exercices/01`, ex.1 · 🟢

Les binômes cartographient le control plane. Tu circules avec Yacine.

### Débrief (3 min) — pièges à pointer

- **B** : static pod = fichier piloté par le **kubelet**, pas le scheduler.
- `NotReady` d'un nœud = **kubelet** de ce nœud, pas l'apiserver → `journalctl -u kubelet`.
- Piège vécu : « apiserver down » alors que c'est le **réseau vers 6443** (on y revient section 3).

---

## Boucle 2 — Modèle d'API, CRD, découverte  [CŒUR] · ~25 min

### Concept (4 min) — slides « Modèle d'API », « CRD », « Découverte »

**Ce que tu dis** :
> « Tout est une ressource : `apiVersion` + `kind`. Nos opérateurs (ArgoCD, Longhorn, ESO,
> Calico, MetalLB) ajoutent leurs propres `kind` via des **CRD**, et on les manipule exactement
> comme du natif. Et quand on ne sait pas : `api-resources` et `explain` répondent tout seuls. »

### Démo (6 min) — commandes EXACTES

```bash
kubectl api-resources | grep -E 'argoproj|longhorn|external-secrets|metallb' 
kubectl get crd | head
kubectl explain externalsecret.spec --recursive | head -30
kubectl get applications.argoproj.io -n ops
```

### Question lancée #2 (2 min)

> « `kubectl explain` va chercher le schéma où ? A) base embarquée dans kubectl · B) auprès de
> l'apiserver (OpenAPI), donc il connaît nos CRD · C) sur internet. »

**Bonne réponse : B.**

### Exo 2 (12 min) — `exercices/01`, ex.2 · 🟢

### Débrief (3 min) — pièges

- **B** : `explain` lit l'**OpenAPI de l'apiserver** → il documente aussi les CRD.
- Conséquence upgrade : une API `beta` retirée casse `explain` **et** les manifests concernés.
- Ambiguïté : `kubectl get volumes` → qualifier `volumes.longhorn.io`.

---

## Boucle 3 — Runtime containerd  [BONUS] · ~12 min

> À faire seulement si accès SSH worker dispo **et** si on a de l'avance. Sinon, 2 phrases en
> démo suffisent : « sous le kubelet, c'est containerd ; on l'inspecte avec `crictl`, pas Docker. »

### Démo (5 min) — sur un worker (SSH)

```bash
sudo crictl ps
sudo crictl images | head
sudo journalctl -u kubelet -n 20 --no-pager
```

### Exo 3 (BONUS) — `exercices/01`, ex.3 · 🟢

### Débrief (2 min)

- Pas de `docker ps` : runtime = **containerd**, dockershim retiré en 1.24.
- Images **OCI** identiques ; seul l'outil d'inspection change.

---

## Repères de timing

| Boucle | Tag | Cible | Si on déborde |
|--------|-----|-------|---------------|
| Posture (S0) | CŒUR | 12 min | incompressible, c'est le cadrage |
| 1 — Control plane | CŒUR | 25 min | garder l'exo, raccourcir la démo SSH |
| 2 — API & CRD | CŒUR | 25 min | garder l'exo (réflexe `explain` = clé du workshop) |
| 3 — containerd | BONUS | 12 min | **couper** : 2 phrases en démo suffisent |

> Total CŒUR ≈ 1h. La boucle 3 est la première à sauter si la matinée prend du retard.
 