# Solutions — Section 06 : Placement & isolation des charges

---

## Exercice 1 — Lire le placement du cluster

```bash
# 1. Taints par nœud
kubectl get nodes -o json | jq '.items[] | {name:.metadata.name, taints:.spec.taints}'
# ou
for n in $(kubectl get nodes -o name); do echo "== $n"; kubectl describe $n | sed -n '/Taints/p'; done

# 2. Labels de nœud (GPU ? rôle ?)
kubectl get nodes --show-labels
kubectl get nodes -L nvidia.com/gpu.present,role

# 3. Tolerations d'un composant système
kubectl -n kube-system get ds calico-node -o jsonpath='{.spec.template.spec.tolerations}' | jq
```

**Triplet pour épingler un LLM sur H100** :

```yaml
spec:
  tolerations:
    - { key: nvidia.com/gpu, operator: Equal, value: present, effect: NoSchedule }
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
          - matchExpressions:
              - { key: nvidia.com/gpu.present, operator: In, values: ["true"] }
  containers:
    - name: llm
      resources:
        limits:
          nvidia.com/gpu: 1
```

**Réponse compréhension** : la toleration **autorise** seulement (franchit le taint). Pour
**forcer** le placement sur le nœud GPU, il manque la **nodeAffinity** (qui *attire* via le
label). Sans elle, le pod peut atterrir n'importe où.

---

## Exercice 2 — DaemonSets & priorités

```bash
kubectl get daemonset -A
kubectl -n kube-system get ds calico-node          # DESIRED == nombre de nœuds ?
kubectl get nodes --no-headers | wc -l             # le comparer
kubectl -n kube-system get ds calico-node -o jsonpath='{.spec.template.spec.tolerations}' | jq
kubectl get priorityclasses
```

**Réponse compréhension** : un DaemonSet d'infra (CNI, kube-proxy, CSI) doit tourner **partout**,
y compris sur des nœuds taintés (master, nœuds spécialisés). D'où des tolerations larges
(souvent `operator: Exists` sur tous les effets). Un pod de DaemonSet `Pending` sur **un seul**
nœud = ce nœud a un **taint non toléré** par ce DaemonSet (ou un souci de ressources/CNI propre
à ce nœud).

---

## Exercice 3 (BONUS) — nodeAffinity dans ton bac-à-sable

```bash
kubectl -n workshop-<prenom> apply -f manifests/llm-placement-demo.yaml
kubectl -n workshop-<prenom> get pod llm-placement-demo -o wide     # se place
# Repointer l'affinity sur un label inexistant, ré-apply :
kubectl -n workshop-<prenom> describe pod llm-placement-demo | sed -n '/Events/,$p'
# → FailedScheduling: 0/N nodes are available: N node(s) didn't match node affinity
```

**Réponse compréhension** : le message `FailedScheduling` détaille la raison par nœud :
- **affinity** → « didn't match node affinity / selector »
- **taint** → « had untolerated taint {…} »
- **ressources** → « Insufficient cpu/memory » (ou « Insufficient nvidia.com/gpu »)

C'est l'outil n°1 pour répondre à « pourquoi mon pod est Pending ».
