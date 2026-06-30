# Solutions — Section 07 : Patterns de pods

---

## Exercice 1 — Lire un pod multi-conteneurs

```bash
# 1. Noms des init et des containers
kubectl -n homol-dev get pod <pod> \
  -o jsonpath='INIT: {.spec.initContainers[*].name}{"\n"}MAIN: {.spec.containers[*].name}{"\n"}'

# 2. Logs ciblés
kubectl -n homol-dev logs <pod> -c <init-name>
kubectl -n homol-dev logs <pod> -c <main-name>

# 3. Quel init bloque ?
kubectl -n homol-dev describe pod <pod> | sed -n '/Init Containers/,/Conditions/p'
kubectl -n homol-dev describe pod <pod> | sed -n '/Events/,$p'
```

**Réponse compréhension** : en `Init:CrashLoopBackOff`, les initContainers s'exécutent **avant**
les conteneurs applicatifs et bloquent le démarrage. Le conteneur principal **n'a jamais été
lancé** — il n'a donc aucun log. Toute l'info est dans l'initContainer fautif (`logs -c <init>`)
et les events.

---

## Exercice 2 (BONUS) — Construire le pattern soi-même

```bash
kubectl -n workshop-<prenom> apply -f manifests/init-sidecar-demo.yaml
kubectl -n workshop-<prenom> get pod init-sidecar-demo          # Init:0/1 (attend "dep")
kubectl -n workshop-<prenom> logs init-sidecar-demo -c wait-dep # boucle d'attente

# Débloquer en créant le Service attendu :
kubectl -n workshop-<prenom> apply -f manifests/dep-service.yaml
kubectl -n workshop-<prenom> get pod init-sidecar-demo -w       # Running, 2/2 (app + logger)
kubectl -n workshop-<prenom> logs init-sidecar-demo -c logger
kubectl -n workshop-<prenom> logs init-sidecar-demo -c app
```

**Réponse compréhension** : un sidecar modélisé en **initContainer `restartPolicy: Always`**
démarre **avant** le conteneur principal et **reste** up. C'est crucial pour un **proxy** (le
trafic de l'appli doit pouvoir sortir dès la première seconde) ou un **agent de logs** (ne pas
perdre les premières lignes) : le sidecar doit être prêt **avant** que l'appli commence à
travailler.

> Note : si le `dep-service.yaml` n'est pas fourni séparément, créer le Service à la main :
> `kubectl -n workshop-<prenom> create service clusterip dep --tcp=80:80` (puis un endpoint, ou
> pointer l'init sur la résolution DNS du Service, selon le script de l'init).
