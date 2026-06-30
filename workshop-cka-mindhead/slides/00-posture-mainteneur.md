---
marp: true
title: "00 — Posture du mainteneur"
paginate: true
---

# Posture du mainteneur

**Quoi observer en arrivant le matin sur un cluster**

Workshop CKA — Cluster MindHead (dev/staging)

Notes : ce n'est pas un cours d'admin. C'est l'état d'esprit avant les outils.
Objectif de la journée : **savoir quoi chercher et où chercher**, pas tout connaître.

---

# Le réflexe : du symptôme vers la cause, pas l'inverse

On ne débogue pas « le cluster ». On débogue **une chose qui ne va pas**, et on remonte.

**Hiérarchie de diagnostic** — on descend une marche à la fois :

```
Pod   →   Workload    →   Node      →   Cluster
(le    (Deployment/    (kubelet,     (control plane,
 conteneur) ReplicaSet,  containerd,    apiserver, etcd,
 plante)   StatefulSet) disque, réseau) CNI, DNS)
```

> 80% des incidents s'arrêtent à la marche 1 ou 2 (Pod / Workload).
> Si on se retrouve au niveau Cluster, c'est rare et c'est sérieux.

---

# Les 4 questions du matin

Avant de toucher quoi que ce soit, on **regarde**. Lecture seule.

1. **Les nœuds sont-ils sains ?** `kubectl get nodes` → tous `Ready` ?
2. **Quels pods ne sont pas `Running` / `Ready` ?** sur tout le cluster
3. **Y a-t-il des événements récents anormaux ?** `kubectl get events`
4. **Les briques plateforme répondent-elles ?** ArgoCD, OpenBao (scellé ?), ingress, Longhorn

```bash
kubectl get nodes -o wide
kubectl get pods -A | grep -vE 'Running|Completed'
kubectl get events -A --sort-by=.lastTimestamp | tail -30
```

---

# État d'esprit

- **Observer avant d'agir.** `describe` et `logs` avant `delete`. Un pod qui crashe raconte
  pourquoi il crashe.
- **Un symptôme n'est pas une cause.** « L'appli est down » → est-ce le pod, le service,
  l'ingress, le secret, le volume ? On isole.
- **Le cluster a une mémoire hors de Kubernetes.** Sessions iSCSI Longhorn, certs kubeadm,
  seal OpenBao : des états vivent sur l'OS, pas dans l'API.
- **Ne pas réparer ce qu'on ne comprend pas.** En dev on peut casser ; le but est de
  comprendre, pas de cliquer jusqu'à ce que ça remarche.

---

# Pour aller plus loin

- La hiérarchie de diagnostic est le fil rouge de **toute** la journée : chaque section ajoute
  un endroit « où chercher ».
- DAT Cluster §[à compléter par Thibaud] — architecture générale & runbooks incidents.
- `references.md` — journal des incidents historiques (Calico cross-subnet, iSCSI Longhorn,
  OpenBao re-sealed, certs kubeadm…).

> Section suivante : **Anatomie du cluster** — on ouvre le capot pour savoir *où* sont ces niveaux.
