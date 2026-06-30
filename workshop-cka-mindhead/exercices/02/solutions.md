# Solutions — Section 02 : Sécurité & contrôle d'accès

---

## Exercice 1 — Lire son identité & ses droits

```bash
kubectl auth whoami
kubectl config current-context
kubectl config view --minify

# Mes droits ici et là
kubectl auth can-i --list -n homol-dev
kubectl auth can-i --list -n workshop-<prenom>

# Reproduire le cas d'un dev (matrice : devs = lecture logs sur leurs ns dev)
kubectl auth can-i delete pods   -n homol-dev --as=dev-user --as-group=devs   # → no
kubectl auth can-i get   pods/log -n homol-dev --as=dev-user --as-group=devs  # → yes (logs)
```

**Réponse compréhension** : `auth can-i --as=...` **n'exécute aucune action** — il pose juste la
question d'autorisation à l'apiserver (SubjectAccessReview). Aucun effet de bord, donc sûr même
en visant un namespace de prod. C'est l'outil n°1 pour reproduire « il dit qu'il n'a pas le droit ».

---

## Exercice 2 — RBAC dans ton bac-à-sable

```bash
# Après avoir remplacé workshop-<prenom> par ton namespace :
kubectl apply -f manifests/pod-reader-role.yaml

SA=system:serviceaccount:workshop-<prenom>:test-reader
kubectl auth can-i list   pods --as=$SA -n workshop-<prenom>   # → yes
kubectl auth can-i create pods --as=$SA -n workshop-<prenom>   # → no
kubectl auth can-i delete pods --as=$SA -n workshop-<prenom>   # → no

# Étendre aux logs : ajouter pods/log au Role, puis :
kubectl auth can-i get pods/log --as=$SA -n workshop-<prenom>  # → yes après ré-apply
```

Ajout dans le `Role` :

```yaml
  - apiGroups: [""]
    resources: ["pods", "pods/log"]
    verbs: ["get", "list", "watch"]
```

**Réponse compréhension** : il est **non autorisé**, pas « explicitement interdit ». RBAC est
**purement additif** : il n'existe pas de règle de déni. L'absence de grant = refus par défaut.
Conséquence pratique : on ne « bloque » pas quelqu'un en ajoutant un deny (ça n'existe pas), on
lui **retire son binding**.

---

## Exercice 3 — L'admission qui rejette

```bash
kubectl apply -f manifests/resourcequota-demo.yaml

# Prérequis : le secret de pull `registry-pull-secret` (type dockerconfigjson) existe déjà
# dans workshop-<prenom> (provisionné par l'ExternalSecret manifests/registry-pull-secret.yaml).

# Pod SANS requests → rejeté à l'admission par la ResourceQuota.
# Pas d'imagePullSecrets ici : le rejet a lieu AVANT tout pull d'image (registre jamais contacté).
kubectl -n workshop-<prenom> run no-req --image=registry.headmind.com/ai-blockchain/software_factory/devops/container-registry/pause:3.10.1 \
  --restart=Never
# Error from server (Forbidden): ... must specify requests.cpu,requests.memory ...

# Pod AVEC requests → admis ET démarre. Registre PRIVÉ → imagePullSecrets obligatoire pour le pull,
# sinon le pod est bien admis mais reste en ImagePullBackOff.
kubectl -n workshop-<prenom> run with-req \
  --image=registry.headmind.com/ai-blockchain/software_factory/devops/container-registry/pause:3.10.1 --restart=Never \
  --overrides='{"spec":{"imagePullSecrets":[{"name":"registry-pull-secret"}],"containers":[{"name":"with-req","image":"registry.headmind.com/ai-blockchain/software_factory/devops/container-registry/pause:3.10.1","resources":{"requests":{"cpu":"100m","memory":"64Mi"},"limits":{"cpu":"200m","memory":"128Mi"}}}]}}'

kubectl get validatingwebhookconfigurations
kubectl get mutatingwebhookconfigurations
kubectl get resourcequota -n workshop-<prenom> -o yaml | sed -n '/status/,$p'
```

> `[à compléter]` : image `pause` interne exacte sur `registry.headmind.com`.

**Réponse compréhension** : le rejet a lieu **avant l'écriture dans etcd** — l'admission est le
dernier étage avant la persistance, donc l'objet refusé n'existe jamais. Un webhook **Mutating**
*aurait pu* injecter des `requests` par défaut (defaulting) et faire passer le pod ; c'est
justement pourquoi **Mutating s'exécute avant Validating** : on complète d'abord, on valide
ensuite le résultat final. Ici il n'y a pas de mutating de defaulting → le `ResourceQuota`
(validating) rejette.
