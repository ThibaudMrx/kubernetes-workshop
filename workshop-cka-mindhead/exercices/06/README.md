# Exercices — Section 06 : Placement & isolation des charges

> Compagnon détaillé de `slides/06-placement.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).
>
> ⚠️ On ne **taint pas** les nœuds réels (ça déplacerait de vraies charges). Les taints se
> **lisent** ; la simulation d'affinity se fait dans `workshop-<prenom>` avec des labels de nœud
> existants (lecture) — sans modifier les nœuds.

---

## Exercice 1 — Lire le placement du cluster  🟢

**Objectif** : lire taints, labels et tolerations pour expliquer un placement.

1. Affiche les **taints** de chaque nœud (en dev, souvent aucun — confirme-le).
2. Affiche les **labels** des nœuds : y a-t-il déjà un label GPU / un label de rôle
   (`[à compléter par Thibaud]`) ?
3. Prends un pod de `kube-system` (ex. `calico-node`) et lis ses **tolerations** : pourquoi
   sont-elles larges ?
4. Rédige le triplet nécessaire pour épingler un LLM sur les H100 :
   **toleration** (taint GPU) + **nodeAffinity** (label GPU) + **`limits: nvidia.com/gpu`**.

**Question de compréhension** : une toleration **attire**-t-elle un pod vers le nœud GPU, ou
l'**autorise**-t-elle seulement ? Quelle pièce manque pour « forcer » le placement ?

---

## Exercice 2 — DaemonSets & priorités  🟢

**Objectif** : reconnaître les charges « 1 par nœud » et lire les priorités.

1. Liste les DaemonSets de tous les namespaces. Pour `calico-node`, vérifie : **1 pod par nœud** ?
   (compare `kubectl get ds` DESIRED/CURRENT au nombre de nœuds).
2. Lis les **tolerations** de `calico-node`. Que se passerait-il pour un nouveau nœud tainté
   `role=database:NoSchedule` ?
3. Liste les `PriorityClasses` et identifie celles qui protègent les composants critiques.

**Question de compréhension** : pourquoi un DaemonSet doit-il généralement tolérer **tous** les
taints ? Que voudrait dire un pod de DaemonSet `Pending` sur **un seul** nœud ?

---

## Exercice 3 (BONUS) — nodeAffinity dans ton bac-à-sable  🟡

**Objectif** : voir l'effet d'une nodeAffinity (sans toucher aux nœuds).

> Dans `workshop-<ton-prenom>`. Manifest `manifests/llm-placement-demo.yaml` (adapté en cible
> **un label de nœud existant**, pas le GPU si absent en dev).

1. Déploie un pod avec une `nodeAffinity` ciblant un label de nœud **existant** → il se place.
2. Change la `nodeAffinity` vers un label **inexistant** → observe le pod rester `Pending` et lis
   l'événement du scheduler (`FailedScheduling`).
3. Conclus sur la différence entre « le pod ne veut aucun nœud » et « aucun nœud ne veut le pod ».

**Question de compréhension** : dans le message `FailedScheduling`, comment distingue-t-on un
échec dû à l'**affinity** d'un échec dû à un **taint non toléré** ou à un **manque de ressources** ?
