# Workshop CKA — Maintenir le cluster MindHead

Workshop technique d'une journée pour former les futurs mainteneurs du cluster Kubernetes
**dev/staging** de HeadMind Partners (projet MindHead).

> **Objectif** : « savoir **quoi** chercher et **où** chercher » quand le cluster ne va pas bien.
> Pas l'autonomie totale en fin de journée. On vise le réflexe de diagnostic, pas l'exhaustivité.

---

## Public

- 5 à 8 participants : équipe **MLOPS** + **Software Factory** (devs qui maintiendront aussi).
- Niveau **intermédiaire** : 2 workshops orientés CKAD/dev déjà suivis. On ne réexplique pas
  ce qu'est un Pod ou un Deployment — on creuse le **pourquoi** et le **comportement en panne**.
- Périmètre proche de la certification **CKA** (administration cluster), pas CKAD (dev).

## Animation

- **Thibaud** — animateur principal, a conçu le cluster, sur le départ. Transfert de connaissance.
- **Yacine** — stagiaire MLOPS, formé en parallèle pendant la session, deviendra le référent.

Animation à 2 : pendant que l'un démontre, l'autre circule et débloque les binômes.

---

## Format pédagogique

Format **interactif en boucles courtes**, pas de cours magistral. Chaque sujet enchaîne :

1. **Concept** (3-5 min) — pose de l'idée, simple.
2. **Démo live** (5-10 min) — l'animateur fait sur le cluster réel, les participants regardent.
3. **Question lancée** (1-2 min) — question A/B/C posée à toute la salle, on vote à main levée.
4. **Exercice** (10-15 min) — individuel ou en binôme, dans `workshop-<prenom>`.
5. **Débrief** (3-5 min) — pièges, « pourquoi ça marche chez X et pas chez Y ».

Le rythme se cale **à la volée**. Pas de timing minute par minute. Les scripts animateur
marquent chaque boucle **`[CŒUR]`** (à faire) ou **`[BONUS]`** (si le temps le permet), pour
arbitrer en direct sans casser la cohérence.

---

## Programme

| # | Section | Slides | Exos |
|---|---------|--------|------|
| 0 | Posture du mainteneur (intro) | `slides/00-posture-mainteneur.md` | — (intégré section 1) |
| 1 | Anatomie du cluster | `slides/01-anatomie.md` | `exercices/01-anatomie/` |
| 2 | Sécurité et contrôle d'accès | `slides/02-securite.md` | `exercices/02-securite/` |
| 3 | Réseau, exposition et stockage | `slides/03-reseau-stockage.md` | `exercices/03-reseau-stockage/` |
| 4 | Déploiement et gestion applicative | `slides/04-deploiement.md` | `exercices/04-deploiement/` |
| 5 | Secrets | `slides/05-secrets.md` | `exercices/05-secrets/` |
| 6 | Placement et isolation des charges | `slides/06-placement.md` | `exercices/06-placement/` |
| 7 | Patterns de pods | `slides/07-patterns-pods.md` | `exercices/07-patterns-pods/` |
| 8 | Exploitation au quotidien | `slides/08-exploitation.md` | `exercices/08-exploitation/` |

**Attention durée** : le programme est dense pour une journée. L'animateur coupe les boucles
`[BONUS]` en priorité. Ordre de compression conseillé si on déborde : section 7, puis les exos
de la 6, puis passer les 5 scénarios de la 8 en récit plutôt qu'en TP.

---

## Le cluster du workshop

Le workshop se déroule **SUR le cluster dev/staging réel** de HeadMind. C'est volontaire : on
apprend sur ce qu'on maintiendra. Pas de kind/minikube, pas de playground externe.

- Aucune démo client en cours → aucune préoccupation de production sur ce cluster pendant la session.
- L'animateur a tous les droits. Les participants utilisent **leur propre kubeconfig**.

### Stack en place

| Brique | Choix HeadMind |
|--------|----------------|
| Provisioning | **kubeadm** |
| Runtime | **containerd** (pas Docker) |
| OS | **Ubuntu** |
| CNI | **Calico** en mode **VXLAN** |
| CSI / stockage | **Longhorn** |
| Load balancer L2 | **MetalLB** (bare-metal) |
| Ingress | **ingress-nginx** |
| Secrets | **OpenBao** (fork Vault) + **External Secrets Operator** |
| GitOps | **ArgoCD**, 2 instances (dev/staging & prod), pattern Root-Apps / Root-Projects / ApplicationSets |
| Registry | **registry.headmind.com** (auth Project Access Token GitLab, scope `read_registry`) |
| CI/CD | **GitLab CI** |

### Topologie

- **dev/staging** (cluster du workshop) : 1 master + N workers banalisés. DNS `*.dev-ia.headmind.com`.
- **prod** (à venir) : 1 master + workers spécialisés par taint (`frontend`, `backend`, `database`).
- **VM 4×H100** (à ajouter) : héberge les LLM (phi, llama, embedding) sur `http://172.17.30.30:31000`.

### Conventions

- **Namespaces applicatifs** : `homol-dev`, `homol-staging`, `homol-prod`, `csrd-dev`, `tprm-dev`,
  `demo-safran-dev`, `tools` (pgadmin)…
- **Namespaces plateforme** : `ops` (ArgoCD), `openbao`, `longhorn-system`, `metallb-system`,
  `ingress-nginx`.
- **RBAC** : DSI `cluster-admin` ; MLOPS `cluster-admin` en dev / lecture en prod ; devs lecture
  des logs sur leurs namespaces **dev uniquement**.
- **AppProjects ArgoCD** : convention `<projet>-<env>` (ex. `homologation-dev`, `csrd-prod`).

---

## Setup à faire EN AMONT par l'animateur

Les exercices d'écriture se font dans un **sous-namespace par participant** : `workshop-<prenom>`.
La consultation (read-only) se fait sur **tout le cluster**.

À préparer avant la session (exemple, à adapter à la liste réelle des participants) :

```bash
# 1. Un namespace par participant
for P in thibaud yacine [à compléter par Thibaud : liste participants]; do
  kubectl create namespace "workshop-$P"
done

# 2. RBAC : chaque participant écrit dans SON namespace
#    (voir manifests détaillés dans exercices/02-securite/manifests/)
#    + un ClusterRole de lecture (logs/get/list) sur tout le cluster pour les exos read-only.
```

> Les manifests RBAC complets (Role local `workshop-editor` + RoleBinding par participant,
> ClusterRole `workshop-reader`) sont fournis et commentés dans
> `exercices/02-securite/manifests/`. Ils servent **aussi de support** à la section 2.

**Vérifier avant le jour J** :
- [ ] Chaque participant a un kubeconfig fonctionnel (`kubectl auth can-i --list`).
- [ ] Les namespaces `workshop-<prenom>` existent.
- [ ] Les RoleBindings sont en place (test : un participant peut créer un pod dans son ns, pas dans `homol-dev`).
- [ ] L'accès aux ingress `*.dev-ia.headmind.com` fonctionne depuis les postes participants.

---

## Légende « niveau de risque » des exercices

Chaque exercice porte une étiquette :

| Étiquette | Signification |
|-----------|---------------|
| 🟢 **Read-only** | Lecture/observation. Aucun effet de bord. Faisable n'importe où sur le cluster. |
| 🟡 **Bac-à-sable** | Écriture, mais **cantonnée à `workshop-<prenom>`**. Réversible. |
| 🔴 **Production (à éviter)** | Manip qui toucherait un namespace plateforme ou applicatif. **Démontrée par l'animateur**, ou faite en lecture seule. Présentée pour comprendre, pas pour exécuter par les participants. |

> Règle d'or du workshop : un participant n'écrit que dans `workshop-<prenom>`. Tout le reste
> se regarde (`get`, `describe`, `logs`), ça ne se modifie pas.

---

## Comment utiliser ce repo

- **`slides/`** — **LE deck projeté = la colonne vertébrale de la journée.** Chaque section
  déroule dans l'ordre : cours → ❓ question lancée → 🛠️ exo → ✅ débrief → cours suivant.
  Concaténés dans l'ordre `00 → 08`, les fichiers forment **un seul PPTX complet** qui guide la
  salle du matin au soir. Pas de charte graphique.
- **`exercices/0X-*/`** — compagnon **détaillé** des slides-exo : `README.md` (énoncés complets),
  `solutions.md` (corrigés commandes/manifests), `manifests/` (YAML). Le deck projette l'énoncé
  court ; le participant ouvre ce dossier pour le détail.
- **`animateur/0X-*-script.md`** — déroulé boucle par boucle pour l'animateur : **commandes
  exactes** à taper en démo, bonne réponse des questions A/B/C, pièges du débrief, et tag
  **`[CŒUR]` / `[BONUS]`** par boucle pour arbitrer la durée en live.
- **`references.md`** — renvois DAT Cluster, docs officielles, et journal des incidents historiques.

### Générer le PPTX unique

Une **seule** frontmatter Marp vit dans `slides/00-posture-mainteneur.md` (le « head » du deck) ;
les fichiers `01 → 08` ne contiennent que des slides (séparées par `---`). Pour produire un PPTX
unique de toute la journée :

```bash
# Concaténer dans l'ordre puis rendre en PPTX (séparateur de slide entre fichiers)
cd workshop-cka-mindhead
{ for f in slides/0?-*.md; do cat "$f"; printf '\n\n---\n\n'; done; } > /tmp/deck.md
marp /tmp/deck.md --pptx -o workshop-mindhead.pptx
# (ou en HTML pour relire : marp /tmp/deck.md -o deck.html)
```

> Thibaud génère le rendu après relecture. Les slides restent volontairement du **contenu brut**
> pour rester éditables et fusionnables sans dépendre d'un thème.

> Convention de placeholder : `[à compléter par Thibaud]` marque une valeur réelle d'infra
> (pool IP MetalLB, subnets Calico, seuil Shamir OpenBao, group paths GitLab…) qui n'est pas
> dans le périmètre de ce repo et doit être renseignée avant la session.
