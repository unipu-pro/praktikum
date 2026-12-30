# Vježba (80 min): isti stack u Docker Composeu i u Kubernetesu

Danas isti stack pokrećete dvaput: jednom s Docker Composeom na jednom hostu, jednom na Kubernetes klasteru (Docker Desktop, jedan čvor). Stack ima dva servisa iz gotovih slika, `cpu-consumer` (troši CPU na svaki zahtjev) i `ram-consumer` (zauzme RAM i drži ga), te generator opterećenja `load`. Uspoređujete tri stvari: **skaliranje** pod opterećenjem, **prekoračenje memorije** i **restart bez prekida** za klijente.

> **Napomena:** video vježbe prikazuje klaster s 3 čvora (kind), a upute koriste Docker Desktop s jednim čvorom (kubeadm). Rezultat je isti; jedina razlika je da su kod vas svi podovi na čvoru `docker-desktop`.

```text
Docker Compose (one host)                     Kubernetes (docker-desktop, 1 node)

load ──► cpu-consumer x N (docker compose     load ──► Service cpu-consumer ──► Pod Pod Pod ...
         up --scale N, by hand)                                                 ▲
ram-consumer (limit 150M)                     HPA: 1..6 pods, CPU 50 % ─────────┘
                                              ram-consumer (limit 150Mi), restarted by the kubelet
```

> ### 🎯 Ishod vježbe
> U repozitoriju `k8s-vjezba-<korisnik>` su Kubernetes manifesti za isti stack kao u `compose.yaml` i zapisi (`results/`) koji pokazuju razliku: u Composeu broj kopija mijenjate ručno i on se izgubi kod sljedećeg `up`, a u Kubernetesu HPA sam skalira `cpu-consumer` gore i dolje; kontejner koji prijeđe memorijski limit u Composeu ostane ugašen, a u Kubernetesu se sam ponovno pokrene; restart `cpu-consumer` u Composeu `load` vidi kao greške, a u Kubernetesu ne.
>
> **Kriteriji prihvaćanja:**
> 1. Repozitorij `unipu-pro/k8s-vjezba-<korisnik>` napravljen je iz templatea `unipu-pro/template-k8s-vjezba`, a rad je na grani `feature/k8s`.
> 2. U `k8s/` su `cpu-consumer.yaml` (Deployment i Service), `cpu-consumer-hpa.yaml`, `ram-consumer.yaml` i `load.yaml`; `kubectl apply -f k8s/` prolazi bez grešaka.
> 3. `results/compose.txt`: ručno skaliranje na 3 kopije, gubitak skaliranja nakon `--force-recreate`, `ram-consumer` u stanju `Exited` s `OOMKilled=true` i `ERROR` linije iz `load` tijekom restarta.
> 4. `results/k8s-hpa.txt`: HPA s više od jednog poda pod opterećenjem i ponovno 1 pod nakon gašenja opterećenja.
> 5. `results/k8s-oom.txt` (`OOMKilled` i `RESTARTS` > 0) i `results/k8s-rollout.txt` (`rollout restart` i `watcher` bez `ERROR` linija).
> 6. Poruke commitova i naslov PR-a slijede Conventional Commits; u opisu PR-a su odgovori na tri pitanja za razumijevanje.
>
> **Predaja:** PR `feature/k8s` → `main` u repozitoriju `k8s-vjezba-<korisnik>`.

| Korak | Okvirno |
|---|---|
| 0. Uvod u kubectl | 5 min |
| 1. Repozitorij i klaster | 5 min |
| 2. Docker Compose: skaliranje, memorija, restart | 15 min |
| 3. Prvi manifesti: Deployment i Service | 15 min |
| 4. HPA pod opterećenjem | 20 min |
| 5. Prekoračenje memorije | 10 min |
| 6. Restart bez prekida | 5 min |
| 7. PR i čišćenje | 5 min |

**Oznake u uputama:** `<korisnik>` je vaš GitHub login malim slovima. Radite na laptopu (WSL ili macOS), s Docker Desktopom.

**Prije vježbe (kod kuće, oko 15 min):** Docker Desktop → *Settings* → *Kubernetes* → *Enable Kubernetes*, način (*provisioning*) **kubeadm**, *Apply*. Zatim instalirajte **metrics-server** (HPA bez njega ne zna koliko CPU-a podovi troše):

```bash
kubectl config use-context docker-desktop
kubectl get nodes        # one node docker-desktop, Ready
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
# the local kubelets have self-signed certificates: metrics-server must accept them (local cluster only)
kubectl -n kube-system patch deployment metrics-server --type json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl top nodes        # after a minute: CPU and memory per node
```

U WSL-u `kubectl` dolazi s Docker Desktopom (*Settings* → *Resources* → *WSL integration*). Ako ga nema: <https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/>.

---

## 0. Uvod u kubectl

Svaka `kubectl` naredba je rečenica: **glagol** (što napraviti) + **imenica** (nad kojom vrstom objekta) + po želji **ime** (koji točno) + **zastavice** (gdje i kako). Kao `docker compose logs load`, samo što imenica nije servis nego vrsta objekta.

```text
kubectl   get        pods         cpu-consumer-7d9f8-x2k4p   -n k8s-vjezba   -o wide
          <verb>     <resource>   [name]                     [flags]
          what?      on what?     which one?                 where? how?
```

| Glagol | Što radi | Primjer |
|---|---|---|
| `get` | popis (kratko) | `kubectl get pods` |
| `describe` | sve o jednom objektu, s događajima (*Events*) | `kubectl describe pod <ime>` |
| `apply -f` | stvori ili promijeni prema YAML-u | `kubectl apply -f k8s/` |
| `delete` | obriši | `kubectl delete pod <ime>` |
| `logs` | ispis kontejnera | `kubectl logs deployment/load` |
| `exec` | naredba u kontejneru | `kubectl exec -it <ime> -- sh` |
| `scale`, `rollout` | broj kopija, ažuriranje | `kubectl scale deployment load --replicas 0` |

Imenice imaju kratice: `pods` = `po`, `deployments` = `deploy`, `services` = `svc`, `namespaces` = `ns`, `horizontalpodautoscalers` = `hpa`. Imenica i ime mogu se spojiti kosom crtom (`deployment/load`), a više imenica zarezom (`kubectl get deploy,svc,pods`). Popis svih imenica: `kubectl api-resources`; opis polja: `kubectl explain deployment.spec`.

---

## 1. Repozitorij i klaster

```bash
gh repo create unipu-pro/k8s-vjezba-<korisnik> --template unipu-pro/template-k8s-vjezba --private --clone
cd k8s-vjezba-<korisnik>
git checkout -b feature/k8s
kubectl get nodes -o wide
```

Pročitajte `README.md` i `compose.yaml`: tri servisa, `load` je u profilu `load`. U `k8s/` je već `00-namespace.yaml`. Svi zapisi idu u `results/` naredbom `... | tee -a results/<datoteka>.txt`.

---

## 2. Docker Compose: skaliranje, memorija, restart

**Skaliranje.** Pokrenite stack i opterećenje, pa ručno tri kopije `cpu-consumer`. `load` šalje na ime `cpu-consumer`, a Compose DNS vraća sve tri kopije.

```bash
docker compose up -d
docker compose --profile load up -d
docker stats --no-stream | tee -a results/compose.txt                    # cpu-consumer near its limit (50 %)
docker compose up -d --scale cpu-consumer=3
docker compose ps --format 'table {{.Name}}\t{{.Status}}' | tee -a results/compose.txt
```

Tko je odlučio da trebaju 3 kopije? Tko bi ih smanjio kad opterećenje stane?

**Restart.** Ponovno stvorite `cpu-consumer` (npr. nakon promjene slike), dok `load` radi:

```bash
docker compose up -d --force-recreate cpu-consumer
docker compose ps --format 'table {{.Name}}\t{{.Status}}' | tee -a results/compose.txt   # how many cpu-consumers now?
docker compose logs load --since 1m | tee -a results/compose.txt
```

**Memorija.** U `compose.yaml` kod `ram-consumer` promijenite `--vm-bytes` sa `100M` na `200M` (limit je `150M`):

```bash
docker compose up -d ram-consumer
sleep 5
docker compose ps -a --format 'table {{.Name}}\t{{.Status}}' | tee -a results/compose.txt
docker inspect k8s-vjezba-ram-consumer-1 --format 'OOMKilled={{.State.OOMKilled}} ExitCode={{.State.ExitCode}}' | tee -a results/compose.txt
```

Vratite `100M` u `compose.yaml` i ugasite sve: `docker compose --profile load down`. Kubernetes i Compose dijele isti Docker Desktop, pa ne pokrećite oba stacka istovremeno.

---

## 3. Prvi manifesti: Deployment i Service

Kubernetes ne pokreće "servis" nego **Pod** (jedan ili više kontejnera). **Deployment** kaže koliko podova, iz koje slike i s kojim resursima, a **Service** daje svim podovima jedno stabilno ime, kao DNS ime servisa u Compose mreži. Usporedite s `compose.yaml`:

`k8s/cpu-consumer.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cpu-consumer
  namespace: k8s-vjezba
spec:
  # no "replicas": the HPA (step 4) owns the number of pods
  selector:
    matchLabels:
      app: cpu-consumer
  template:                       # the pod: what every copy looks like
    metadata:
      labels:
        app: cpu-consumer         # the selector above and the Service find pods by this label
    spec:
      containers:
        - name: cpu-consumer
          image: registry.k8s.io/hpa-example:latest
          ports:
            - containerPort: 80
          resources:
            requests:             # reserved on the node: the scheduler and the HPA use this
              cpu: 200m
              memory: 64Mi
            limits:               # like deploy.resources.limits in compose.yaml
              cpu: 500m
              memory: 128Mi
---
# TODO: Service "cpu-consumer" in the same namespace, selector app: cpu-consumer, port 80 -> targetPort 80
```

Dopišite Service (hint: `apiVersion: v1`, `kind: Service`, `spec.selector`, `spec.ports`; <https://kubernetes.io/docs/concepts/services-networking/service/>). Zatim:

```bash
kubectl apply -f k8s/
kubectl config set-context --current --namespace k8s-vjezba   # no more -n k8s-vjezba
kubectl get deployment,replicaset,pod,service -o wide
kubectl port-forward service/cpu-consumer 8080:80             # second terminal: curl localhost:8080 -> OK!
```

Obrišite jedan pod (`kubectl delete pod <ime>`) i odmah `kubectl get pods`. Što se dogodilo i tko je to napravio?

---

## 4. HPA pod opterećenjem

Napišite još dva manifesta:

- `k8s/load.yaml`: Deployment `load`, 1 replika, slika `busybox:1.37`, a `command` je isti kao kod servisa `load` u `compose.yaml`.
- `k8s/cpu-consumer-hpa.yaml`: `HorizontalPodAutoscaler` (`autoscaling/v2`) za Deployment `cpu-consumer`, od 1 do 6 podova, cilj prosječno 50 % CPU-a od `requests`. Dodajte `behavior.scaleDown.stabilizationWindowSeconds: 30` (zadano je 300 s, predugo za vježbu). Hint: <https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/>.

```bash
kubectl apply -f k8s/
kubectl get hpa cpu-consumer --watch          # TARGETS cpu: x%/50%, REPLICAS grows; Ctrl+C after ~2 min
kubectl get hpa,pods -o wide | tee -a results/k8s-hpa.txt   # all pods on node docker-desktop (one node)
kubectl top pods | tee -a results/k8s-hpa.txt
```

Ugasite opterećenje i pričekajte da HPA smanji broj podova:

```bash
kubectl scale deployment load --replicas 0
kubectl get hpa cpu-consumer --watch          # back to 1 after ~1 min
kubectl get hpa,pods -o wide | tee -a results/k8s-hpa.txt
kubectl describe hpa cpu-consumer | tail -n 15 | tee -a results/k8s-hpa.txt   # the events: why and when it scaled
```

Vratite opterećenje za korak 6: `kubectl scale deployment load --replicas 1`.

---

## 5. Prekoračenje memorije

Napišite `k8s/ram-consumer.yaml`: Deployment `ram-consumer`, 1 replika, slika `polinux/stress:latest`, `command` i `args` kao `command` u `compose.yaml` (`stress` u `command`, ostalo u `args`), a memorija `requests` i `limits` `150Mi`. Primijenite ga, provjerite da radi (`Running`), pa promijenite `100M` u `200M` i ponovno `kubectl apply`.

```bash
kubectl get pods -l app=ram-consumer --watch      # OOMKilled, CrashLoopBackOff, RESTARTS grows; Ctrl+C after ~1 min
kubectl get pods -l app=ram-consumer | tee -a results/k8s-oom.txt
kubectl describe pod -l app=ram-consumer | grep -A 4 "Last State" | tee -a results/k8s-oom.txt
```

Zašto razmaci između restarta rastu? Vratite `100M` i `kubectl apply -f k8s/`.

---

## 6. Restart bez prekida

Dodajte u kontejner `cpu-consumer` (ispod `resources`) **readinessProbe** (Service šalje promet samo podu koji je spreman) i **preStop** pauzu (pod se gasi tek kad ga Service makne):

```yaml
          readinessProbe:
            httpGet:
              path: /
              port: 80
            periodSeconds: 2
            timeoutSeconds: 3      # default 1 s: under load the probe fails and the pod leaves the Service
            failureThreshold: 3
          lifecycle:
            preStop:
              sleep:
                seconds: 5
```

```text
Without preStop:
  t=0.0s  SIGTERM -> Apache stops
  t=0.0s  removal from Service starts
  t=0.5s  removal done            <- requests between 0 and 0.5s FAIL

With preStop (sleep 5):
  t=0.0s  removal from Service starts, preStop sleeps
  t=0.5s  removal done, no new requests arrive
  t=5.0s  SIGTERM -> Apache stops <- nobody notices
```

`load` šalje zahtjeve najbrže što može i služi za mjerenje **skaliranja**: pod njim `cpu-consumer` odgovara sporo, pa `load` javlja `download timed out` i kad ništa ne restartate. Za **dostupnost** koristimo **watcher**: jedan zahtjev u sekundi, `ERROR` samo kad zahtjev stvarno ne uspije. Zato prvo ugasite opterećenje.

```bash
kubectl apply -f k8s/
kubectl scale deployment load --replicas 0
# --watch takes one resource type; wait: 1 pod, 1/1 Ready; Ctrl+C
kubectl get pods -l app=cpu-consumer --watch
kubectl run watcher --image busybox:1.37 --restart Never -- \
  sh -c 'while true; do wget -q -T 5 -O /dev/null http://cpu-consumer || echo "$(date +%T) ERROR"; sleep 1; done'
sleep 10
# baseline: no ERROR lines
kubectl logs watcher
kubectl rollout restart deployment/cpu-consumer
kubectl rollout status deployment/cpu-consumer | tee -a results/k8s-rollout.txt
# expected: 0
kubectl logs watcher | grep -c ERROR | tee -a results/k8s-rollout.txt
kubectl delete pod watcher
```

Za usporedbu (po želji): maknite `readinessProbe` i `preStop`, `kubectl apply -f k8s/`, ponovno pokrenite watcher i `rollout restart`. Sada se obično pojavi nekoliko `ERROR` linija.

---

## 7. PR i čišćenje

```bash
git status --short                 # k8s/*.yaml, results/*.txt, compose.yaml unchanged
git add k8s results
git commit -m "<type>: ..."
git push -u origin feature/k8s
gh pr create --base main --title "<type>: ..."
kubectl delete -f k8s/             # the cluster stays, the lab is gone
```

U opis PR-a upišite odgovore na pitanja ispod.

## Pitanja za razumijevanje (u opis PR-a)

1. Nakon `--force-recreate` u Composeu ostao je jedan `cpu-consumer` umjesto tri. Zašto? Zašto se broj podova u Kubernetesu ne izgubi kad ponovno pokrenete `kubectl apply`, i zašto u Deploymentu nema polja `replicas`?
2. `ram-consumer` je prešao limit u oba stacka. Što je ostalo u Composeu, a što u Kubernetesu? Što bi u Composeu promijenio `restart: on-failure`, a što Kubernetes i dalje radi što Compose na jednom hostu ne može?
3. Zašto `--force-recreate` u Composeu daje `ERROR` linije u `load`, a `kubectl rollout restart` u `watcher` ne? Zašto za restart koristimo `watcher`, a ne `load`? Što točno rade `readinessProbe` i `preStop`?

## Kad zapne

| Simptom | Uzrok i rješenje |
|---|---|
| `kubectl -n kube-system get pods`: kube-proxy u `CrashLoopBackOff` (Service ne radi, `wget` timeout ili `Connection refused`) | Kubernetes je uključen s *kind*; u *Settings* → *Kubernetes* odaberite *kubeadm* i *Reset cluster* |
| `kubectl apply` odmah nakon `kubectl delete -f k8s/`: dio objekata nedostaje | namespace se još briše; pričekajte da `kubectl get ns k8s-vjezba` javi NotFound pa ponovite apply |
| HPA `TARGETS` je `<unknown>/50%` | metrics-server ne radi ili još nema mjerenja: `kubectl -n kube-system get pods`, pričekajte minutu; Deployment mora imati `requests.cpu` |
| Pod u `ImagePullBackOff` ili `ErrImagePull` | krivo ime slike ili nema mreže; `kubectl describe pod <ime>`, dio *Events* |
| `exec format error` (Mac s Apple Silicon) | slike su samo za `amd64`; u Docker Desktopu uključite Rosetta emulaciju (*Settings* → *General*) |
| `kubectl apply`: `namespaces "k8s-vjezba" not found` | `kubectl apply -f k8s/` primjenjuje datoteke abecedno: namespace je u `00-namespace.yaml` da bude prvi; ponovite `kubectl apply -f k8s/` |
| `port-forward` vraća grešku | Service nema podova: `kubectl get endpoints cpu-consumer`; labela u `selector` mora biti ista kao u podu |
