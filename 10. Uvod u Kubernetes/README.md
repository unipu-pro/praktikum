# Tjedan 10: Uvod u Kubernetes

Termin: blok A, predavanje (80 min) + pauza + blok B, vježba (80 min).

> **Ishod vježbe:** svaki student iz templatea `unipu-pro/template-k8s-vjezba` stvara repozitorij `unipu-pro/k8s-vjezba-<korisnik>`, pokreće isti stack (`cpu-consumer`, `ram-consumer`, `load`) u Docker Composeu i na Kubernetes klasteru u Docker Desktopu (kubeadm, 1 čvor) te zapisima u `results/` pokazuje razliku u skaliranju (ručno `--scale` vs HPA), kod prekoračenja memorije (`Exited` vs restart) i kod restarta (greške vs `rollout restart` bez prekida). Kriteriji prihvaćanja su na vrhu [blok-b-vjezba.md](blok-b-vjezba.md).

| Datoteka | Sadržaj |
|---|---|
| [blok-a-predavanje.pptx](blok-a-predavanje.pptx) | Predavanje (80 min, 32 slajda): zašto orkestracija, deklarativni model i petlja usklađivanja; arhitektura Docker Composea i Kubernetesa (control plane i čvorovi), put jednog `docker compose up` i jednog `kubectl apply`, GKE; rječnik objekata s Kubernetes ikonama i gruba mapa na Compose; objekti (Pod, Service, Deployment i ReplicaSet, labele, Namespace, ConfigMap i Secret, resursi, probe, HPA) uz usporedbu s Composeom; `compose.yaml` i manifest jedan uz drugi; Docker Desktop Kubernetes i `kubectl`; vježba; provjera razumijevanja |
| [blok-b-vjezba.md](blok-b-vjezba.md) | Vježba (80 min, uvod u `kubectl` i 7 koraka): repozitorij i klaster; Compose (skaliranje, memorija, restart); Deployment i Service; HPA pod opterećenjem; prekoračenje memorije; restart bez prekida; PR |
| `template-k8s-vjezba/` | Sadržaj template repozitorija `unipu-pro/template-k8s-vjezba` (README, `compose.yaml`, `k8s/00-namespace.yaml`, prazan `results/`) |
| `k8s-vjezba-lab/` | Rješenje: svi manifesti u `k8s/`; skriveno lokalnim `.gitignore` |

## Raspored vježbe (80 min)
| Korak u [blok-b-vjezba.md](blok-b-vjezba.md) | Okvirno |
|---|---|
| 0. Uvod u kubectl | 5 min |
| 1. Repozitorij i klaster | 5 min |
| 2. Docker Compose: skaliranje, memorija, restart | 15 min |
| 3. Prvi manifesti: Deployment i Service | 15 min |
| 4. HPA pod opterećenjem | 20 min |
| 5. Prekoračenje memorije | 10 min |
| 6. Restart bez prekida | 5 min |
| 7. PR i čišćenje | 5 min |

## Priprema
- **Nastavnik (dan prije):** template repozitorij `unipu-pro/template-k8s-vjezba` iz mape `template-k8s-vjezba/` (naredbe u `instructor-notes.md`, odjeljak 2) i proba cijele vježbe na svom Docker Desktopu.
- **Studenti (kod kuće):** Docker Desktop → Kubernetes uključen s *kubeadm*, 1 čvor, metrics-server (upute na vrhu [blok-b-vjezba.md](blok-b-vjezba.md), odlomak *Prije vježbe*).

## Predaja (praktični zadatak 10)
PR `feature/k8s` u repozitoriju `k8s-vjezba-<korisnik>` s manifestima u `k8s/`, zapisima u `results/` i odgovorima na tri pitanja u opisu.
