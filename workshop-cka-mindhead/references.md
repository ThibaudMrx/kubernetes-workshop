# Références

Renvois pour aller plus loin après le workshop. Trois familles : la **doc interne HeadMind**
(le DAT Cluster fait foi), la **doc officielle** des composants, et le **journal des incidents**
vécus sur ce cluster — qui sert de fil rouge pédagogique tout au long de la journée.

---

## Documentation interne HeadMind

> Le **DAT Cluster** (Document d'Architecture Technique) est la source de vérité. Les sections
> ci-dessous sont à pointer depuis les slides « pour aller plus loin ». Les numéros exacts sont
> `[à compléter par Thibaud]` selon la version en vigueur du DAT.

| Sujet | Renvoi |
|-------|--------|
| Architecture générale du cluster | DAT Cluster §[à compléter par Thibaud] |
| Provisioning kubeadm & topologie nœuds | DAT Cluster §[à compléter par Thibaud] |
| Réseau Calico (VXLAN) & plan d'adressage | DAT Cluster §[à compléter par Thibaud] |
| MetalLB — pool IP L2 | DAT Cluster §[à compléter par Thibaud] |
| Longhorn — classes de stockage, replicas | DAT Cluster §[à compléter par Thibaud] |
| OpenBao — topologie, seal Shamir, détenteurs des key-shares | DAT Cluster §[à compléter par Thibaud] |
| ArgoCD — instances dev/prod, App-of-Apps | DAT Cluster §[à compléter par Thibaud] |
| RBAC — matrice DSI / MLOPS / devs | DAT Cluster §[à compléter par Thibaud] |
| Registry GitLab & Project Access Tokens | DAT Cluster §[à compléter par Thibaud] |
| Plan d'ajout VM 4×H100 (LLM) | DAT Cluster §[à compléter par Thibaud] |
| Procédures de maintenance & rotation certs | DAT Cluster §[à compléter par Thibaud] |

Autres sources internes :
- Dépôts GitOps ArgoCD (Root-Apps / Root-Projects / ApplicationSets) : `[à compléter par Thibaud]`
- Registry interne : `registry.headmind.com` — auth par Project Access Token GitLab (scope `read_registry`)
- Runbooks incidents : `[à compléter par Thibaud]`

---

## Documentation officielle des composants

### Kubernetes / cœur
- Concepts : https://kubernetes.io/docs/concepts/
- `kubectl` reference : https://kubernetes.io/docs/reference/kubectl/
- API & versionning : https://kubernetes.io/docs/reference/using-api/
- CRD / API extension : https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/
- Admission controllers : https://kubernetes.io/docs/reference/access-authn-authz/admission-controllers/
- RBAC : https://kubernetes.io/docs/reference/access-authn-authz/rbac/
- Pod Security Admission : https://kubernetes.io/docs/concepts/security/pod-security-admission/
- Taints & tolerations : https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/
- Assigning pods (affinity) : https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
- Priority & preemption : https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/
- Init containers : https://kubernetes.io/docs/concepts/workloads/pods/init-containers/
- Sidecar containers : https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/
- Network Policies : https://kubernetes.io/docs/concepts/services-networking/network-policies/

### Provisioning & runtime
- kubeadm : https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/
- kubeadm — renouvellement des certificats : https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/
- kubeadm — upgrade : https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/
- containerd : https://containerd.io/docs/
- `crictl` (debug runtime) : https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/

### Réseau & stockage
- Calico : https://docs.tigera.io/calico/latest/about/
- Calico — VXLAN vs IPIP : https://docs.tigera.io/calico/latest/networking/configuring/vxlan-ipip
- MetalLB (L2) : https://metallb.universe.tf/configuration/_advanced_l2_configuration/
- ingress-nginx : https://kubernetes.github.io/ingress-nginx/
- Longhorn : https://longhorn.io/docs/
- Longhorn — troubleshooting / volumes : https://longhorn.io/docs/latest/maintenance/

### GitOps, secrets
- ArgoCD : https://argo-cd.readthedocs.io/
- ArgoCD — App of Apps : https://argo-cd.readthedocs.io/en/stable/operator-manual/cluster-bootstrapping/
- ArgoCD — ApplicationSet : https://argo-cd.readthedocs.io/en/stable/operator-manual/applicationset/
- ArgoCD — AppProject : https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/#projects
- Helm : https://helm.sh/docs/
- Kustomize : https://kubectl.docs.kubernetes.io/references/kustomize/
- OpenBao : https://openbao.org/docs/
- OpenBao — seal/unseal : https://openbao.org/docs/concepts/seal/
- External Secrets Operator : https://external-secrets.io/latest/

---

## Préparation à la certification CKA

- Curriculum CKA : https://github.com/cncf/curriculum
- killer.sh (simulateur) — fourni avec l'examen
- Kubernetes the Hard Way (pour comprendre le control plane à la main) :
  https://github.com/kelseyhightower/kubernetes-the-hard-way

---

## Journal des incidents historiques (fil rouge du workshop)

Ces incidents réels servent d'exemples « pourquoi ça marche chez X et pas chez Y » dans les
débriefs. Ils sont **vécus sur ce cluster** — c'est ce qui les rend pédagogiques.

| Incident | Section où il est exploité | Leçon |
|----------|---------------------------|-------|
| **Calico cross-subnet** : trafic pod-à-pod KO entre nœuds de subnets différents, résolu en passant d'IPIP à **VXLAN** | 03, 08 | Le mode d'encapsulation CNI dépend de la topologie réseau sous-jacente |
| **Longhorn iSCSI orphelin** : volume bloqué, session iSCSI restée accrochée après crash d'un nœud | 03, 08 | Le stockage distribué garde un état hors de Kubernetes (sessions iSCSI sur l'OS) |
| **Longhorn replicas dupliqués sur un seul nœud** : « 3 replicas » mais tous sur la même machine → fausse redondance | 03 | Vérifier l'anti-affinité des replicas, pas juste leur nombre |
| **OpenBao re-sealed après restart de pod** : secrets indisponibles, ESO en erreur, applis qui ne démarrent plus | 05, 08 | Un Bao qui redémarre est **scellé** : il faut le **unseal** manuellement (Shamir) |
| **Certificats kubeadm expirés à 1 an** : apiserver/kubelet qui refusent les connexions | 02, 08 | Les certs kubeadm ont une durée de vie d'1 an — la rotation est une tâche de maintenance |
| **Crash d'une VM / perte d'un master** | 08 | Distinguer perte d'un worker (reschedule) vs perte du master (control plane indispo) |

> Détails, dates et post-mortems complets : `[à compléter par Thibaud]` (runbooks internes).
