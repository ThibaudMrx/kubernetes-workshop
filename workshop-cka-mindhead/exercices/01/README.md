# Exercices — Section 01 : Anatomie du cluster

> Compagnon détaillé des slides-exo de `slides/01-anatomie.md`.
> Toute la section est **🟢 Read-only** : on observe, on ne modifie rien. Faisable depuis
> n'importe quel kubeconfig participant.

Légende risque : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).

---

## Exercice 1 — Cartographier le control plane  🟢

**Objectif** : localiser les 4 composants du control plane et comprendre comment ils tournent.

1. Liste les pods du control plane dans `kube-system` et le **nœud** qui les héberge.
2. Affiche le static pod du `kube-apiserver` et trouve l'argument qui fixe le **port 6443**
   (`--secure-port`). *(Lecture via l'API ; le fichier `/etc/kubernetes/manifests/` n'est
   accessible qu'en SSH sur le master — l'animateur le montre.)*
3. Vérifie l'état des nœuds et, si l'un est `NotReady`, dis **quel composant** porte cet état.

**Question de compréhension** : si `kubectl get nodes` répond mais qu'un nœud est `NotReady`,
le problème est-il plutôt côté apiserver ou côté kubelet de ce nœud ?

---

## Exercice 2 — Découverte d'API & CRD  🟢

**Objectif** : se servir de l'API comme documentation, sans moteur de recherche.

1. Liste toutes les ressources du groupe **`longhorn.io`** et indique lesquelles sont
   *namespaced*.
2. Avec `kubectl explain`, trouve le champ qui fixe le **nombre de replicas** d'un `Volume`
   Longhorn.
3. Compte les `Application` ArgoCD dans le namespace **`ops`** et identifie le **groupe d'API**
   qui les sert.

**Question de compréhension** : pourquoi `kubectl get volumes` peut-il être ambigu sur ce
cluster, et comment lever l'ambiguïté ?

---

## Exercice 3 (BONUS) — Le runtime containerd  🟢

**Objectif** : voir qu'en dessous de Kubernetes, c'est containerd qui exécute.

> Nécessite un accès SSH à un worker — **fait par l'animateur en démo** si les participants
> n'ont pas d'accès nœud.

1. Sur un worker, liste les conteneurs avec `crictl ps` (et **pas** `docker ps`).
2. Retrouve un pod applicatif de `homol-dev` côté Kubernetes (`kubectl`) **et** côté runtime
   (`crictl`), et fais le lien via l'ID/po­d.
3. Affiche les logs du kubelet de ce nœud.

**Question de compréhension** : pourquoi `docker ps` ne renvoie rien (ou n'existe pas) sur nos
nœuds, alors que les conteneurs tournent bien ?
