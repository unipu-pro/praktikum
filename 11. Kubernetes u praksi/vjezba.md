# Samostalna vježba: Ollama stack iz Composea u Kubernetes

Ovaj tjedan nema predavanja. Cijeli termin radite samostalno: stack iz 4. tjedna (`ollama-server`, `ollama-pull`, `open-webui` na mreži `backend`) iz `compose.yaml` u svom repozitoriju `praktikum-<korisnik>` prevodite u Kubernetes manifeste i pokrećete ga na klasteru u Docker Desktopu (kubeadm, 1 čvor) iz 10. tjedna. Upute su namjerno kratke: objašnjeni su samo objekti koje na vježbi 10. tjedna niste pisali, sve ostalo znate ili nađete u dokumentaciji.

```text
Docker Compose (network backend)              Kubernetes (namespace praktikum)

ollama-server ── volume ollama-models          Deployment ollama-server ── PVC ollama-models
ollama-pull (restart: "no", depends_on)        Job ollama-pull (retries until the server answers)
open-webui ── volume open-webui-data           Deployment open-webui ── PVC open-webui-data
  127.0.0.1:3000:8080                            kubectl port-forward service/open-webui 3000:8080
.env (OLLAMA_BASE_URL, OLLAMA_MODEL)           ConfigMap
```

> ### 🎯 Ishod vježbe
> U repozitoriju `praktikum-<korisnik>` je mapa `k8s/` s manifestima za isti Ollama stack kao u `compose.yaml`. Nakon `kubectl apply -f k8s/` model se sam povuče, Open WebUI na <http://localhost:3000> odgovara na poruku, a model ostaje na disku i kad obrišete pod `ollama-server`.
>
> **Kriteriji prihvaćanja:**
> 1. Rad je na grani `feature/k8s-ollama`, a `compose.yaml` je nepromijenjen.
> 2. U `k8s/` su Namespace `praktikum`, ConfigMap, dva PersistentVolumeClaima, Deploymenti i Servisi za `ollama-server` i `open-webui` te Job `ollama-pull`. Na praznom klasteru `kubectl apply -f k8s/` prolazi iz prvog pokušaja.
> 3. Nema ponovljenih vrijednosti: URL servera i ime modela su samo u ConfigMapu, a pod ih dobiva preko `envFrom` ili `configMapKeyRef`.
> 4. `ollama-server` ima `readinessProbe` s naredbom `ollama list` (kao `healthcheck` u Composeu), a oba Deploymenta imaju `resources.requests`.
> 5. U opisu PR-a je ispis `kubectl get pvc,job,deployment,pod,service`, ispis `ollama list` prije i poslije `kubectl delete pod` za `ollama-server` te snimka zaslona odgovora u Open WebUI-ju.
> 6. Zadnji commit podiže **minor** verziju (release-please): prefiks potražite u [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/#summary). U opisu PR-a su odgovori na tri pitanja s kraja uputa.
>
> **Predaja:** PR `feature/k8s-ollama` → `main` u repozitoriju `praktikum-<korisnik>`.

**Oznake u uputama:** `<korisnik>` je vaš GitHub login malim slovima. Radite na laptopu (WSL ili macOS) s Docker Desktopom i Kubernetesom iz 10. tjedna (`kubectl get nodes`: jedan čvor `docker-desktop`, `Ready`). Compose stack ugasite prije početka (`docker compose down`), jer oba dijele isti Docker Desktop.

**Prije vježbe (kod kuće):** slike su velike (`ollama/ollama` oko 7 GB, `open-webui` oko 6 GB), a Kubernetes u Docker Desktopu koristi iste slike kao Docker. Ako ih nemate od 4. tjedna, povucite ih unaprijed: `docker compose pull ollama-server open-webui`. Bez toga prvo pokretanje traje i pola sata.

## Početak

```bash
cd praktikum-<korisnik>
git checkout main
git pull
git checkout -b feature/k8s-ollama
mkdir k8s
kubectl config use-context docker-desktop
```

Prođite `compose.yaml` servis po servis i za svaki ključ odlučite koji ga Kubernetes objekt ili polje zamjenjuje. Ono što ste radili u 10. tjednu (Namespace, Deployment, Service, `resources`, `readinessProbe`, `port-forward`) ovdje se ne objašnjava; pogledajte svoje manifeste u `k8s-vjezba-<korisnik>`. `kubectl explain <objekt>.spec` opisuje svako polje.

---

## Novi objekti

### PersistentVolumeClaim (PVC): imenovani volumen

Pod je potrošan: kad ga obrišete, nestane sve što je zapisao u kontejner. U Composeu podatke čuva imenovani volumen (`ollama-models:`), u Kubernetesu **PersistentVolumeClaim**: "trebam 5 GiB diska". Klaster ga sam ispuni stvarnim diskom (**PersistentVolume**) preko **StorageClassa**; na Docker Desktopu to je mapa na disku Docker Desktop VM-a (`kubectl get storageclass`). Deployment volumen prvo navede u `spec.template.spec.volumes`, a kontejner ga montira kroz `volumeMounts`, kao `ollama-models:/root/.ollama` u Composeu.

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: app-data
  namespace: my-namespace
spec:
  accessModes:
    - ReadWriteOnce            # one node mounts it read-write
  resources:
    requests:
      storage: 1Gi
---
# in the Deployment pod template
    spec:
      containers:
        - name: app
          volumeMounts:
            - name: data
              mountPath: /var/lib/app
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: app-data
```

PVC živi neovisno o podu: obrišete li pod, novi pod dobije isti disk. Obrišete li PVC (npr. `kubectl delete -f k8s/`), obriše se i disk, kao `docker compose down -v`. Dva poda ne bi smjela istovremeno pisati u isti model, zato Deploymentu s PVC-om dodajte `strategy.type: Recreate` (stari pod stane prije nego novi krene). Više: <https://kubernetes.io/docs/concepts/storage/persistent-volumes/>.

### ConfigMap: `.env` u klasteru

Na predavanju 10. tjedna (slajd *Namespace, ConfigMap i Secret*) vidjeli ste ConfigMap i `envFrom`. Ovdje zamjenjuje `.env`: jedno mjesto za `OLLAMA_BASE_URL` i `OLLAMA_MODEL`, koje koriste i `open-webui` i `ollama-pull`. Razmislite što u `OLLAMA_BASE_URL` piše umjesto `ollama-server` iz Compose mreže (hint: ime Servisa). Kad varijabla u kontejneru mora imati **drugo ime** od ključa u ConfigMapu (`ollama-pull` čita `OLLAMA_HOST`), koristite `valueFrom.configMapKeyRef`:

```yaml
          env:
            - name: TARGET_URL           # name inside the container
              valueFrom:
                configMapKeyRef:
                  name: app-config
                  key: BASE_URL          # key in the ConfigMap
```

Varijablu iz `env` u naredbi kontejnera koristite kao `$(TARGET_URL)` u `command`/`args`, ili kroz `sh -c`. Više: <https://kubernetes.io/docs/concepts/configuration/configmap/>.

### Job: posao koji završi

Deployment uvijek drži pod živim: pod koji izađe ponovno se pokrene, beskonačno. `ollama-pull` treba povući model i **završiti**, kao `restart: "no"` u Composeu. Za to služi **Job**: pokreće pod dok jednom ne završi s izlaznim kodom 0, i onda stane (`Complete`).

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: one-shot
  namespace: my-namespace
spec:
  backoffLimit: 6              # give up after 6 failed attempts
  template:                    # a pod template, like in a Deployment, but without labels/selector
    spec:
      restartPolicy: OnFailure # Never or OnFailure; a Job never uses Always
      containers:
        - name: one-shot
          image: busybox:1.37
          command:
            - sh
            - -c
            - echo done
```

`kubectl get jobs` (`COMPLETIONS 1/1`), `kubectl logs job/<ime>`. Job je nakon stvaranja nepromjenjiv: ako promijenite njegov `template`, prvo `kubectl delete job <ime>`, pa ponovno `apply`. Više: <https://kubernetes.io/docs/concepts/workloads/controllers/job/>.

### Nema `depends_on`

Kubernetes nema redoslijed pokretanja: `kubectl apply -f k8s/` stvori sve odjednom. Ako `ollama-pull` krene prije nego `ollama-server` odgovara, `ollama pull` padne, a Job ga ponovno pokrene nakon 10 s, 20 s, 40 s ... sve dok ne uspije ili ne potroši `backoffLimit`. S `restartPolicy: OnFailure` ponovno se pokreće kontejner u istom podu, pa pokušaje vidite u stupcu `RESTARTS` (`kubectl get pods`), a s `Never` svaki pokušaj je novi pod. `open-webui` se pokrene i bez modela i spoji se na server čim on proradi. Umjesto "čekaj pa pokreni" (Compose) Kubernetes radi "pokušavaj dok ne uspije" (petlja usklađivanja).

### Exec proba: `healthcheck` s naredbom

U 10. tjednu `readinessProbe` je slala HTTP zahtjev (`httpGet`). Proba može i pokrenuti naredbu u kontejneru, kao `healthcheck.test` u Composeu: pod je spreman kad naredba vrati 0.

```yaml
          readinessProbe:
            exec:
              command:
                - cat
                - /tmp/ready
            periodSeconds: 5
            timeoutSeconds: 5
```

Više: <https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/>.

---

## Provjera

```bash
kubectl apply -f k8s/
kubectl config set-context --current --namespace praktikum
# Ctrl+C when the Job is Complete and both pods are 1/1 Ready (first pull takes a few minutes)
kubectl get pods --watch
kubectl get pvc,job,deployment,pod,service
kubectl logs job/ollama-pull
kubectl exec deploy/ollama-server -- ollama list
kubectl port-forward service/open-webui 3000:8080
```

U drugom terminalu ili pregledniku otvorite <http://localhost:3000> i pošaljite poruku modelu `llama3.2:1b`. Zatim obrišite pod `ollama-server` i provjerite je li model ostao:

```bash
kubectl delete pod -l app=ollama-server
kubectl get pods --watch
kubectl exec deploy/ollama-server -- ollama list
```

Na kraju sve obrišite i provjerite da manifesti rade na praznom klasteru (kriterij 2):

```bash
kubectl delete -f k8s/
# wait until NotFound
kubectl get namespace praktikum
kubectl apply -f k8s/
```

## Predaja

```bash
git status --short
git add k8s
git commit -m "<type>: ..."
git push -u origin feature/k8s-ollama
gh pr create --base main --title "<type>: ..."
```

U opis PR-a stavite ispise iz *Provjere*, snimku zaslona i odgovore na pitanja.

## Pitanja za razumijevanje (u opis PR-a)

1. Što se dogodi s modelom kad obrišete pod `ollama-server`, a što kad pokrenete `kubectl delete -f k8s/`? Koja Compose naredba odgovara kojem slučaju?
2. Compose čeka `ollama-server` zahvaljujući `depends_on: condition: service_healthy`. Kako je `ollama-pull` u Kubernetesu ipak povukao model? Koliko je pokušaja trebalo (`kubectl get pods`, stupac `RESTARTS`)?
3. Zašto `ollama-pull` nije Deployment? Što bi se dogodilo da jest?

## Kad zapne

| Simptom | Uzrok i rješenje |
|---|---|
| PVC ostaje `Pending` | nema StorageClassa ili ime ne postoji; `kubectl get storageclass`, ne navodite `storageClassName` (koristi se zadani) |
| Job `ollama-pull` u `BackoffLimitExceeded` | server se nije podigao na vrijeme ili je kriv URL; `kubectl logs job/ollama-pull`, `kubectl get endpoints ollama-server`, pa `kubectl delete job ollama-pull` i `kubectl apply -f k8s/` |
| `kubectl apply`: `field is immutable` za Job | Job se ne mijenja; `kubectl delete job ollama-pull` pa `apply` |
| Pod `OOMKilled` ili `Pending` (*Insufficient memory*) | model i Open WebUI trebaju više RAM-a; podesite `resources` ili povećajte memoriju u *Docker Desktop* → *Settings* → *Resources* |
| Open WebUI ne vidi model | `OLLAMA_BASE_URL` mora pokazivati na **ime Servisa** i port 11434; `kubectl exec deploy/open-webui -- env \| grep OLLAMA` |
| `open-webui` se stalno restarta | dodali ste `livenessProbe`: pri prvom pokretanju Open WebUI nekoliko minuta preuzima embedding model i ne odgovara; koristite samo `readinessProbe` |
| Pod `ollama-pull` u `CrashLoopBackOff` na početku | očekivano dok `ollama-server` ne proradi (nema `depends_on`); pričekajte |
| `namespaces "praktikum" not found` | datoteke se primjenjuju abecedno; namespace u `00-namespace.yaml` |
| `port-forward` ne radi | Service nema podova (`kubectl get endpoints open-webui`) ili pod još nije `Ready` |
