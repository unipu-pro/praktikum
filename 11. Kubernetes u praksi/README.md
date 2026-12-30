# Tjedan 11: Kubernetes u praksi

Termin: bez predavanja; cijeli termin (2 × 80 min) je samostalna vježba s minimalnim uputama.

> **Ishod vježbe:** svaki student Ollama stack iz 4. tjedna (`ollama-server`, `ollama-pull`, `open-webui`) iz `compose.yaml` u repozitoriju `praktikum-<korisnik>` prevodi u Kubernetes manifeste u mapi `k8s/` i pokreće ga na Docker Desktop Kubernetesu (kubeadm, 1 čvor): model se sam povuče, Open WebUI odgovara na <http://localhost:3000>, a model preživi brisanje poda. Kriteriji prihvaćanja su na vrhu [vjezba.md](vjezba.md).

| Datoteka | Sadržaj |
|---|---|
| [vjezba.md](vjezba.md) | Samostalna vježba: ishod i kriteriji, kratka objašnjenja novih objekata (PersistentVolumeClaim, ConfigMap, Job, nema `depends_on`, exec proba), provjera, predaja, pitanja, *Kad zapne* |
| `rjesenje/k8s/` | Rješenje (manifesti); skriveno lokalnim `.gitignore` |

## Preduvjeti
- Kubernetes u Docker Desktopu iz 10. tjedna (kubeadm, 1 čvor); metrics-server nije potreban.
- Repozitorij `praktikum-<korisnik>` s `compose.yaml` iz 4. tjedna (`ollama/ollama:0.40.13`, `ghcr.io/open-webui/open-webui:v0.13.3`, model `llama3.2:1b`).
- Oko 4 GB slobodne memorije u Docker Desktopu (*Settings* → *Resources*).

## Predaja (praktični zadatak 11)
PR `feature/k8s-ollama` u repozitoriju `praktikum-<korisnik>` s manifestima u `k8s/`, ispisima i snimkom zaslona te odgovorima na tri pitanja u opisu.
