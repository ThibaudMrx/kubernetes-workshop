# Setup RBAC + kubeconfigs participants (à faire EN AMONT)

Provisionne, pour chaque participant : un namespace `workshop-<prenom>`, un droit
d'**écriture local** dans ce namespace, un droit de **lecture cluster-wide**, et un
**kubeconfig** prêt à distribuer.

Modèle d'auth : **certificat client** (cluster kubeadm). Dans le cert :
- `CN = workshop-<prenom>` → l'**identité** (= `name:` du RoleBinding).
- `O   = workshop`         → le **groupe** (= `name:` du ClusterRoleBinding).

## Niveaux RBAC — qui est « au cluster », qui est « par namespace »

| Objet | Portée | Combien |
|-------|--------|---------|
| `Role` workshop-editor + `RoleBinding` | namespace `workshop-<prenom>` | **un par participant** |
| `ClusterRole` workshop-reader + `ClusterRoleBinding` | **cluster** | **un seul, partagé** |

Autrement dit, au **niveau cluster** tu ne poses que **2 objets** (lecture pour tout
le groupe), créés **une fois**. Le reste est par-participant.

## Ordre d'exécution

Lancer avec **ton kubeconfig admin** (cluster-admin), depuis ce dossier :

```bash
# 0) renseigner la liste réelle
$EDITOR participants.env          # remplir PARTICIPANTS=(...)

# 1) namespaces + RBAC
./10-namespaces-and-rbac.sh

# 2) certs + kubeconfigs  → ./kubeconfigs/kubeconfig-<prenom>.yaml
./20-gen-certs.sh

# 3) contrôle des droits (utilise --as, pas besoin des kubeconfig participants)
./30-verify.sh
```

> Sous Windows : lancer ces scripts depuis **WSL**, **Git Bash**, ou directement
> **sur le master** (ils n'utilisent que `kubectl`, `openssl`, `base64`).

## Distribution

Donne à chaque participant **son** fichier `kubeconfigs/kubeconfig-<prenom>.yaml`
(transport privé : il contient sa clé privée). Côté participant :

```bash
export KUBECONFIG=./kubeconfig-yacine.yaml
kubectl auth can-i --list           # voir ses droits
kubectl get pods -n homol-dev       # lecture OK partout
kubectl run test --image=nginx      # écriture OK seulement dans workshop-yacine
```

## Réglages

- **Validité du cert** : `CERT_DAYS` (défaut **180 j ≈ 6 mois**). Surchargeable :
  `CERT_DAYS=30 ./20-gen-certs.sh`. Plafonné par `--cluster-signing-duration` du
  controller-manager (défaut 1 an) — si c'est abaissé chez vous, la durée réelle suit ce plafond.
- **Durcir la lecture** : le `ClusterRole` workshop-reader autorise `get/list/watch`
  sur `*`, donc aussi les **Secrets de tout le cluster**. Acceptable sur ce
  dev/staging ; sinon édite `10-namespaces-and-rbac.sh` pour retirer `secrets`.

## Nettoyage après le workshop

```bash
source ./participants.env
for P in "${PARTICIPANTS[@]}"; do kubectl delete namespace "workshop-$P" --ignore-not-found; done
kubectl delete clusterrolebinding workshop-reader-binding --ignore-not-found
kubectl delete clusterrole        workshop-reader        --ignore-not-found
```
