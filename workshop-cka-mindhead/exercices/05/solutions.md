# Solutions — Section 05 : Secrets (OpenBao + ESO)

---

## Exercice 1 — Diagnostiquer la chaîne du secret

```bash
# 1. État OpenBao
kubectl -n openbao get pods
kubectl -n openbao exec -it <bao-pod> -- bao status
#   Sealed: true/false | Total Shares | Threshold

# 2. La chaîne ESO côté homol-dev
kubectl -n homol-dev get externalsecret postgres
kubectl -n homol-dev describe externalsecret postgres     # SecretStoreRef, remoteRef, status
kubectl get clustersecretstore,secretstore -A             # comment ESO joint OpenBao

# 3. Le Secret k8s produit (sans dévoiler la valeur)
kubectl -n homol-dev get secret postgres-credentials
kubectl -n homol-dev get secret postgres-credentials -o jsonpath='{.data}' | jq 'keys'  # clés seulement
```

**Réponse compréhension** : on commence par **OpenBao** (`bao status`). Si `Sealed: true`, rien
en aval ne peut marcher → **unseal d'abord**. Recréer le Secret k8s à la main est une fausse
bonne idée car ESO le **réécrase** (ou échoue) au prochain `refreshInterval` : on aurait masqué
le symptôme sans réparer la source. On répare la **source** (OpenBao), pas la copie.

---

## Exercice 2 — Lire une rotation (sans la faire)

```bash
kubectl -n homol-dev get externalsecret postgres -o jsonpath='{.spec.refreshInterval}{"\n"}'
kubectl -n homol-dev describe externalsecret postgres | sed -n '/Status/,$p'
#   chercher : SecretSynced=True, "Refresh time", dernière synchro
```

**Procédure de rotation (attendue)** :
1. Changer la valeur **dans OpenBao** au chemin `dev/homologation/postgres`.
2. Attendre le `refreshInterval` (ou forcer un refresh ESO) → le `Secret` k8s est ré-écrit.
3. Vérifier `describe externalsecret` : `SecretSynced=True`, nouvelle date.
4. **Redémarrer le pod** applicatif **si** le secret est consommé en **variable d'env** (env figé
   au démarrage). Si monté en **volume projeté**, la mise à jour se propage sans restart.

**Réponse compréhension** : modifier le `Secret` k8s directement ne tient pas car ESO en est le
**propriétaire** : il le resynchronise depuis OpenBao au `refreshInterval` et écrase toute modif
manuelle. La vérité est dans OpenBao.

---

## Exercice 3 (BONUS) — Simuler la chaîne ESO

```bash
# Avec un chemin de test + SecretStore fournis ([à compléter par Thibaud]) :
kubectl -n workshop-<prenom> apply -f manifests/externalsecret-demo.yaml
kubectl -n workshop-<prenom> get externalsecret demo -w        # passe SecretSynced
kubectl -n workshop-<prenom> get secret demo-secret            # créé automatiquement

# Mettre en erreur : remoteRef vers un chemin inexistant
kubectl -n workshop-<prenom> describe externalsecret demo      # SecretSyncedError + message
```

**Réponse compréhension** : c'est le **contrôleur ESO** qui crée l'objet `Secret`, pas toi. Si tu
supprimes le `Secret` mais pas l'`ExternalSecret`, ESO **le recrée** au cycle suivant (il en est
propriétaire et réconcilie l'état désiré). Même logique que la réconciliation ArgoCD (section 4).
