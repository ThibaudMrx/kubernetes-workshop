# Solutions — Section 01 : Anatomie du cluster

> Commandes attendues + points de débrief. Les sorties exactes dépendent du cluster
> (`[à compléter par Thibaud]` là où une valeur réelle est nécessaire).

---

## Exercice 1 — Cartographier le control plane

**1. Pods du control plane + nœud hôte**

```bash
kubectl get pods -n kube-system -o wide \
  | grep -E 'kube-apiserver|etcd|kube-scheduler|kube-controller-manager'
```

Attendu : les 4 composants en `Running`, tous sur le **master** (1 master en dev/staging).
Leur nom se termine par le nom du nœud (`kube-apiserver-<master>`), signature des static pods.

**2. Argument du port 6443**

```bash
# Via l'API (lecture du PodSpec du static pod)
kubectl -n kube-system get pod kube-apiserver-<master> \
  -o jsonpath='{.spec.containers[0].command}' | tr ',' '\n' | grep -i secure-port
# → --secure-port=6443
```

Côté master (SSH, démo animateur) : le manifest source est `/etc/kubernetes/manifests/kube-apiserver.yaml`.

**3. État des nœuds**

```bash
kubectl get nodes -o wide
kubectl describe node <node-NotReady> | sed -n '/Conditions/,/Addresses/p'
```

**Réponse compréhension** : l'état `Ready/NotReady` est porté par le **kubelet** du nœud
(condition `Ready`). Si l'apiserver répond mais qu'un nœud est `NotReady`, on regarde **ce
nœud** : `journalctl -u kubelet -f`, pression disque/mémoire, ou CNI (Calico) en échec. Le
control plane n'est pas en cause.

---

## Exercice 2 — Découverte d'API & CRD

**1. Ressources du groupe longhorn.io + namespaced ?**

```bash
kubectl api-resources --api-group=longhorn.io
# Colonne NAMESPACED : true/false. La plupart des objets Longhorn (volumes, replicas, engines)
# sont namespaced dans longhorn-system.
```

**2. Champ replicas d'un Volume Longhorn**

```bash
kubectl explain volume.spec --api-version=longhorn.io/v1beta2 | grep -i replica
kubectl explain volume.spec.numberOfReplicas --api-version=longhorn.io/v1beta2
# → spec.numberOfReplicas
```

> Lien section 3 : « 3 replicas » annoncés ≠ 3 replicas **sur des nœuds différents**
> (incident des replicas dupliqués sur un seul nœud).

**3. Applications ArgoCD dans ops**

```bash
kubectl get applications.argoproj.io -n ops
kubectl get applications.argoproj.io -n ops --no-headers | wc -l   # le compte
kubectl api-resources | grep -i application   # groupe : argoproj.io
```

**Réponse compréhension** : `kubectl get volumes` est ambigu car plusieurs groupes peuvent
exposer un `kind` proche / un nom court partagé. On lève l'ambiguïté en qualifiant le groupe :
`kubectl get volumes.longhorn.io`. (Réflexe utile aussi pour `applications` → `applications.argoproj.io`.)

---

## Exercice 3 (BONUS) — Le runtime containerd

```bash
# Sur un worker (SSH)
sudo crictl ps                       # conteneurs en cours (CRI)
sudo crictl images                   # images OCI présentes
sudo crictl ps --name <substr>       # filtrer un pod homol-dev
sudo journalctl -u kubelet -f        # logs du kubelet
```

Faire le lien Kubernetes ↔ runtime :

```bash
kubectl -n homol-dev get pod <pod> -o wide      # nœud + pod
# puis sur ce nœud :
sudo crictl pods --name <pod>                   # le sandbox correspondant
```

**Réponse compréhension** : `docker ps` ne montre rien car le runtime est **containerd**, pas
le démon Docker. Kubernetes parle au **CRI** (containerd) directement depuis k8s 1.24 (dockershim
retiré). Les images restent au format **OCI**, identiques ; seul l'outil d'inspection change
(`crictl`/`ctr` au lieu de `docker`).
