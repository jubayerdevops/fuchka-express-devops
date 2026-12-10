# 🥟 Fuchka Express DevOps: Jubayer's Tea Adda ☕

> Ostad · Mastering DevOps · Module 13: DevOps Monitoring & Automation Essentials
> Built by **Jubayer Hossen** · GitHub: [@jubayerdevops](https://github.com/jubayerdevops)

## 📋 Mission Progress

| # | Mission | Marks | Status |
|---|---|---|---|
| 1 | Hire the Butler | 10 | ✅ Done |
| 2 | Morning Report | 10 | ✅ Done |
| 3 | Two Kitchens | 10 | ✅ Done |
| 4 | Open the Shop | 20 | ✅ Done |
| 5 | Eid Rush | 15 | ⏳ |
| 6 | The Night Watchman | 15 | ✅ Done |
| 7 | Chaos Night | 10 | ⏳ |
| 8 | Postmortem | 10 | ⏳ |

## 🗺️ Lab Setup

| Role | Machine | Address | What runs there |
|---|---|---|---|
| Jenkins controller (Linux) | Ubuntu 24.04 VM (VirtualBox), hostname `jubayer-shop` | `http://192.168.56.10:8080` | Jenkins LTS 2.580.3, installed with **apt**, running as a **systemd** service |
| `shop` agent (label `linux`) | Same Ubuntu VM, user `shopagent` | SSH `192.168.56.10:22` | Pipeline workloads, Docker, the 3-tier app |
| Jenkins (Windows) | Windows 11 host | `http://127.0.0.1:8081` | Jenkins LTS 2.580.3, installed with the **MSI**, running as a **Windows service** |
| `accounts-pc` agent (label `windows`) | Windows 11 host | Connects to the controller over WebSocket | PowerShell jobs |

**VM networking (VirtualBox):**
- Adapter 1 = **NAT**, for internet access (apt, Docker Hub).
- Adapter 2 = **Host-only**, with the static IP `192.168.56.10/24`, so Windows always reaches the VM at the same address.

The static IP was set with NetworkManager:
```bash
sudo nmcli connection modify "<host-only connection>" ipv4.method manual ipv4.addresses 192.168.56.10/24
sudo nmcli connection up "<host-only connection>"
```

```
                ┌─────────────── Ubuntu VM  jubayer-shop (192.168.56.10) ───────────────┐
 Browser ─8080─►│  Jenkins controller ───SSH (credential: shop-ssh)───►  shop agent     │
                └──────────────▲────────────────────────────────────────────────────────┘
                               │ WebSocket (inbound, port 8080)
 Windows 11 ── accounts-pc agent            Windows Jenkins (MSI)  :8081
```

## 📁 Repository Structure

```
README.md          this file, with all screenshots embedded
app/               3-tier app (React -> Django -> Postgres) + Jenkinsfile + docker-compose.yml
jenkins/           Jenkinsfile.morning-report, .two-kitchens, .eid-rush, .eid-over, .chaos-monkey
terraform/         Eid Rush infrastructure
scripts/linux/     bash scripts
scripts/windows/   PowerShell scripts
zabbix/            docker-compose.yml + exported templates / dashboard
screenshots/       S1 ... S10
```

## 🧰 Git & GitHub Setup

The repo lives on Windows and is pushed to GitHub. Jenkins reads the pipelines from GitHub ("Pipeline as Code").

```powershell
cd "...\Assignment\fuchka-express-devops"
git init -b main                                    # new repo, main branch called "main"

# Identity for THIS repo only (no --global): I use two GitHub accounts on one PC,
# and GitHub links commits to an account by email
git config user.name "Jubayer Hossen"
git config user.email "<email of the jubayerdevops account>"

git status                                          # secret check: read the list before every commit
git add .
git commit -m "Mission 1: ..."

# Empty public repo created on GitHub first (no README/.gitignore, so the first push doesn't conflict)
git remote add origin git@github-devops:jubayerdevops/fuchka-express-devops.git
git push -u origin main                             # -u: later a plain "git push" is enough
```

- **`github-devops` is an SSH host alias** from `~/.ssh/config`. It tells SSH which key (that is, which GitHub account) to use for this repo.
- **Git tracks files, not folders.** Empty folders like `app/` only appear on GitHub once they contain a file.
- **`.gitignore`** keeps keys, `.env`, `secret-file`, tfstate and tfvars out of Git. A secret committed once stays in the **history** even after you delete the file.

---

## Mission 1: Hire the Butler 🤵

**Goal:** install Jenkins on Linux (apt, systemd) and on Windows (MSI), create the admin user `jubayerdevops-admin`, set the System Message, and connect two agents: `shop` (Linux, SSH) and `accounts-pc` (Windows, inbound).

### 1.1 Jenkins on Linux (apt + systemd)

```bash
# Java 21 - Jenkins is a Java application
sudo apt update
sudo apt install -y fontconfig openjdk-21-jre-headless
java -version

# Add the official Jenkins LTS repository; apt verifies packages with its GPG key
sudo mkdir -p /etc/apt/keyrings
sudo wget -O /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  | sudo tee /etc/apt/sources.list.d/jenkins.list

# Install Jenkins and run it as a systemd service (starts on every boot)
sudo apt update
sudo apt install -y jenkins
sudo systemctl enable --now jenkins
systemctl status jenkins

# Unlock password for the setup wizard
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```

The setup wizard: unlock → **Install suggested plugins** → admin user **`jubayerdevops-admin`** → Jenkins URL `http://192.168.56.10:8080/`.

### 1.2 Jenkins on Windows (MSI)

1. Installed Java 21: `winget install --id EclipseAdoptium.Temurin.21.JDK -e`
2. Ran the official LTS **`jenkins.msi`**:
   - Service logon: **LocalSystem**
   - Port: **8081** (8080 belongs to the Linux controller)
   - Java home: the Temurin JDK 21 folder
3. Verified the service with `Get-Service jenkins` → `Running`.
4. Unlocked it with `C:\ProgramData\Jenkins\.jenkins\secrets\initialAdminPassword` and opened `http://127.0.0.1:8081`.

| | Linux | Windows |
|---|---|---|
| Install method | apt repository + GPG key | MSI installer |
| Service manager | systemd: `systemctl status/enable jenkins` | Windows Services: `Get-Service jenkins` |
| Start on boot | `systemctl enable` | Startup type *Automatic* |
| Data folder | `/var/lib/jenkins` | `C:\ProgramData\Jenkins\.jenkins` |
| Logs | `journalctl -u jenkins` | Event Viewer / `jenkins.err.log` |

### 1.3 Admin user and System Message

- Admin user: **`jubayerdevops-admin`** (full name *Jubayer Hossen*)
- *Manage Jenkins → System → System Message*: **`Fuchka Express CI: run by Jubayer`**

### 1.4 Agent `shop` (Linux, over SSH, label `linux`)

The controller logs in to `shop` with an SSH **key** (never a password), copies `agent.jar` there and runs jobs through it.

```bash
# Dedicated agent user
sudo useradd -m -s /bin/bash shopagent

# Key pair: private key -> Jenkins Credentials, public key -> authorized_keys
sudo ssh-keygen -t ed25519 -N "" -C "jenkins-to-shop" -f /root/jenkins_shop_key
sudo mkdir -p /home/shopagent/.ssh /home/shopagent/jenkins
sudo cp /root/jenkins_shop_key.pub /home/shopagent/.ssh/authorized_keys
sudo chown -R shopagent:shopagent /home/shopagent
sudo chmod 700 /home/shopagent/.ssh
sudo chmod 600 /home/shopagent/.ssh/authorized_keys

# Test: must log in without a password
sudo ssh -i /root/jenkins_shop_key shopagent@192.168.56.10 "whoami && java -version"
```

| Setting | Value |
|---|---|
| Credential | ID `shop-ssh`, *SSH Username with private key*, username `shopagent`. The private key lives only in Jenkins (encrypted), never in this repo |
| Remote root directory | `/home/shopagent/jenkins` |
| Labels | `linux` |
| Launch method | *Launch agents via SSH*, host `192.168.56.10` |
| Host key verification | *Manually trusted key* (remembers the fingerprint on first connect, refuses it if it changes) |

### 1.5 Agent `accounts-pc` (Windows, inbound, label `windows`)

An **inbound** agent connects *to* the controller, so the Windows PC doesn't need an SSH server. The controller's TCP agent port is disabled, so the agent connects over **WebSocket** through the normal web port 8080.

| Setting | Value |
|---|---|
| Remote root directory | `C:\jenkins-agent` |
| Labels | `windows` |
| Launch method | *Launch agent by connecting it to the controller* |

```powershell
mkdir C:\jenkins-agent -Force
cd C:\jenkins-agent
curl.exe -sO http://192.168.56.10:8080/jnlpJars/agent.jar
java -jar agent.jar -url http://192.168.56.10:8080/ -secret <agent-secret> -name accounts-pc -webSocket -workDir "C:\jenkins-agent"
# -> INFO: WebSocket connection open
# -> INFO: Connected
```

> The agent secret works like a password, so it is not shown in this README or in any screenshot.

### 📸 Mission 1 Screenshots

**S1: Jenkins dashboard with the System Message and both agents online**
![S1](screenshots/S1-butler.png)

**Nodes: `shop` (Linux) and `accounts-pc` (Windows 11) online**
![Nodes](screenshots/S1b-nodes.png)

**Admin user `jubayerdevops-admin`**
![Admin user](screenshots/S1c-admin-user.png)

**Jenkins on Windows (MSI) opened in the web console on port 8081**
![Windows Jenkins](screenshots/S1d-windows-jenkins.png)

**Linux Jenkins running as a systemd service (`enabled`, `active (running)`)**
![Linux systemd](screenshots/S1e-linux-systemd.png)

**Windows Jenkins running as a Windows service**
![Windows service](screenshots/S1f-windows-service.png)

---

## Mission 2: Morning Report 🌅

**Goal:** every morning, a pipeline on `shop` collects the server's health (hostname, uptime, CPU load, memory, disk, top 5 processes, `docker ps`, open ports), grades each metric **A / B / C / F**, publishes an HTML report card, archives it, and marks the build **UNSTABLE** if any metric gets an F.

```
cron('H 8 * * *') ─► pipeline on shop (label linux) ─► morning-report.sh
                                                          │ collect → grade → report/index.html
                                                          ▼
                        HTML Publisher + archiveArtifacts │ any F → UNSTABLE
```

### 2.1 Docker on `shop`

`docker ps` is one of the metrics, and Mission 4 deploys with Docker Compose.

```bash
docker --version                       # Docker 29.10.1 was already installed on the VM
# if missing:
# sudo apt install -y docker.io docker-compose-v2 && sudo systemctl enable --now docker

sudo usermod -aG docker shopagent      # Jenkins jobs on shop run as shopagent
sudo -u shopagent docker ps            # test AS shopagent -> no "permission denied"
sudo -u shopagent ss -tulpn | head     # open ports (process names are only visible to root)
```

- **`-aG`** means *append* to the group. Plain `-G` would replace all of the user's groups.
- **The `docker` group is effectively root access** (a container can mount `/`), so only trusted users go in it.
- **Group changes apply at the next login.** The running agent must reconnect: Jenkins → Nodes → `shop` → *Disconnect* → *Launch agent*.
- I noticed **port 80 is already listening** on the VM. Something to check before Mission 4: `sudo ss -tlnp | grep ':80 '`.

### 2.2 HTML Publisher plugin

*Manage Jenkins → Plugins → Available plugins →* **HTML Publisher** → Install. It adds a link on each build page that shows the HTML report inside Jenkins.

### 2.3 The report script: [`scripts/linux/morning-report.sh`](scripts/linux/morning-report.sh)

```bash
bash scripts/linux/morning-report.sh <output_dir>    # writes <output_dir>/index.html + style.css
# exit code 0 = no F grades, 2 = at least one F (Jenkins turns that into UNSTABLE)
```

**What it collects and how it grades:**

| Metric | Source | A | B | C | F |
|---|---|---|---|---|---|
| Hostname | `hostname` | info only | | | |
| Uptime | `/proc/uptime` | ≥ 1 day | ≥ 1 hour | ≥ 10 min | < 10 min (just rebooted) |
| CPU load | `/proc/loadavg` ÷ `nproc` | < 50% | < 75% | < 100% | ≥ 100% |
| Memory | `free -m` (uses *available*) | < 60% | < 75% | < 90% | ≥ 90% |
| Disk `/` | `df` | < 60% | < 75% | < 85% | ≥ 85% |
| Top 5 processes | `ps --sort=-%cpu` (busiest one) | < 50% | < 80% | < 95% | ≥ 95% |
| Docker | `docker ps -a` | all OK | | exited containers | daemon down / restarting / unhealthy |
| Open ports | `ss -tulpn` (public TCP ports) | ≤ 5 | ≤ 10 | ≤ 15 | > 15 |

**Things I learned writing it:**
- **CPU load only means something relative to the core count.** A load of 2.0 is 100% on 2 cores, but only 12% on 16 cores.
- **Memory: use `available`, not `free`.** Linux fills free RAM with cache it can drop at any time.
- **Overall grade = the worst grade.** `A < B < C < F` also sorts alphabetically, so a plain string comparison finds it.
- **Escape command output before putting it into HTML** (`<`, `>`, `&`), or it can break the page.
- **CSS lives in a separate `style.css`.** Jenkins' Content Security Policy blocks inline `<style>` in published HTML reports, but allows stylesheets from the report itself.
- **Exit codes are how a script talks to CI.** `exit 2` means "finished, but something is graded F".
- **Line endings:** `.sh` files must be saved with **LF**. A CRLF file from Windows fails on Linux with `$'\r': command not found`.

### 2.4 Manual test on the VM, as the Jenkins user

Before automating anything, I ran the script the same way Jenkins will: on `shop`, as `shopagent`.

```bash
git clone https://github.com/jubayerdevops/fuchka-express-devops.git /tmp/fx   # public repo, no login needed
sudo -u shopagent bash /tmp/fx/scripts/linux/morning-report.sh /tmp/mr-test
echo "exit code: $?"
```

```
METRIC           VALUE                                         GRADE
Uptime           up 30 minutes                                 C
CPU load         load 0.34 on 4 cores = 8%                     A
Memory           49% used (3910 MB total)                      A
Disk /           53% used                                      A
Top process      4.5% CPU                                      A
Docker           0 running, 0 exited, 0 restarting, 0 unhealthy A
Open ports       4 public TCP ports                            A
OVERALL GRADE: C
Report written to /tmp/mr-test/index.html
exit code: 0
```

- **Overall C:** the overall grade is the worst grade, and the VM had only been up for 30 minutes.
- **Exit code 0:** a C is not an F, so the build will stay green.
- The report files are owned by `shopagent`, which proves the script ran with the agent's permissions.

### 2.5 The pipeline: [`jenkins/Jenkinsfile.morning-report`](jenkins/Jenkinsfile.morning-report)

**Which file does what:**

| File | Role |
|---|---|
| `scripts/linux/morning-report.sh` | **The worker:** checks the server, grades it, writes the HTML report |
| `jenkins/Jenkinsfile.morning-report` | **The instructions for Jenkins:** run the worker on `shop`, every morning, then publish the report |
| `.gitattributes` | **Helper:** keeps LF line endings so Windows doesn't break Linux files |

| Jenkinsfile part | Meaning |
|---|---|
| `agent { label 'linux' }` | Run on a node labelled `linux`, which is `shop` |
| `cron('H 8 * * *')` | Every day in the 8 o'clock hour. `H` = a fixed "hashed" minute picked from the job name, so jobs don't all start at 08:00 sharp |
| `sh(..., returnStatus: true)` | Get the script's exit code instead of failing the build |
| `rc == 2` → `unstable(...)` | Any F → build **UNSTABLE** (yellow) |
| `rc` other than 0 → `error(...)` | The script crashed → build **FAILURE** (red) |
| `post { always { ... } }` | Archive the report as an artifact and publish it with HTML Publisher, even when UNSTABLE |

### 2.6 The Jenkins job

**SCM** (Source Control Management) = Git/GitHub. The job only *points* to the Jenkinsfile in the repo:

*New Item → `morning-report` → Pipeline*

| Field | Value |
|---|---|
| Definition | Pipeline script from SCM |
| SCM | Git, `https://github.com/jubayerdevops/fuchka-express-devops.git` (public, no credentials) |
| Branch | `*/main` |
| Script Path | `jenkins/Jenkinsfile.morning-report` |

```
git push ─► GitHub ◄─reads─ Jenkins job ─► runs the script on shop ─► 📄 report card in Jenkins
```

- **The cron trigger only exists after the first run.** Jenkins reads `triggers { cron(...) }` when it reads the Jenkinsfile. After build #1, *Configure → Triggers* shows "Build periodically: `H 8 * * *`".

**Build #1: `Finished: SUCCESS`** (overall grade C, because the VM had only been up 37 minutes):

![Console of build #1](screenshots/S2b-console-success.png)

**The job page:** the report is archived as a build artifact (`index.html`, `style.css`), and HTML Publisher added the **Morning Report** link in the left menu:

![Job page with artifacts](screenshots/S2c-job-page.png)

### 📸 S2: The Morning Report grade card

![S2](screenshots/S2-report-card.png)

The raw data below the grades (`df -h`, top 5 processes, `docker ps -a`, `ss -tulpn`):

![Report details](screenshots/S2d-report-details.png)

**Spotted in the report:** ports **80** and **3000** are already listening on the VM. Mission 4's app must not collide with them. Check with `sudo ss -tlnp | grep -E ':(80|3000) '`.

### 2.7 Test: an F marks the build UNSTABLE

I overloaded the CPU on `shop` and ran the job again:

```bash
sudo apt install -y stress-ng
stress-ng --cpu 4 --timeout 300s &     # all 4 cores at 100% for 5 minutes
# wait ~1 minute (the load average climbs slowly), then Build Now
```

Result: CPU load **8.45 on 4 cores = 211% → F**, overall grade **F**, and **build #2 is UNSTABLE** (orange "!"). The report is still archived and published, because `post { always }` runs for every result.

![Build #2 UNSTABLE](screenshots/S2e-unstable-build.png)

![Report with an F](screenshots/S2f-report-with-F.png)

**⚠️ Problem I hit:** with `--cpu 4` on a 4-core VM, **the whole VM froze**, because nothing was left for SSH, the desktop and Jenkins.

| How to stop it | |
|---|---|
| `kill %1` | in the same terminal (job number 1 = the command started with `&`) |
| `pkill stress-ng` | from any terminal (kill by name) |
| wait | `--timeout 300s` stops it by itself |
| VirtualBox → *Machine → Reset* | if nothing responds |

**Safer ways to force an F next time:**
```bash
nice -n 19 stress-ng --cpu 4 --timeout 120s &   # lowest priority: VM stays responsive, load still rises
fallocate -l 9G /tmp/fill.img                   # disk -> ~89% = F, instant, no CPU load
rm /tmp/fill.img                                # always clean up!
```

**Real finding from the report:** the busiest process was `colord-sane` at 90% CPU, a desktop colour service stuck in a loop. Fix: `sudo systemctl restart colord`. This is exactly what a morning report is for.

### ✅ Mission 2 checklist

| Requirement | Where |
|---|---|
| Collect hostname, uptime, CPU load, memory (`free -m`), disk (`df -h`), top 5 processes, `docker ps`, open ports (`ss -tulpn`) on `shop` | `morning-report.sh`, `agent { label 'linux' }` |
| HTML report card (HTML Publisher) grading each metric A/B/C/F | `publishHTML`, S2 |
| Any F → build UNSTABLE | `unstable(...)` when the exit code is 2, build #2 |
| Scheduled with `cron('H 8 * * *')` | `triggers { }` in the Jenkinsfile |
| Report archived as a build artifact | `archiveArtifacts`, job page |

## Mission 3: Two Kitchens 🍳

**Goal:** one parameterized pipeline, `TARGET = linux | windows | both`. The Linux kitchen cleans `/tmp` and rotates the app logs; the Windows kitchen reports disk usage and services and cleans the temp folder. With `both`, they run **in parallel**. If one fails, `post { failure { ... } }` says clearly **which kitchen** failed.

```
                    ┌─► Linux Kitchen   (shop)        : clean /tmp, rotate app logs, summary
 Build ─TARGET=both─┤        in parallel
                    └─► Windows Kitchen (accounts-pc) : disk usage, running services, clean temp
```

**Which file does what:**

| File | Role |
|---|---|
| `scripts/linux/linux-kitchen.sh` | **Linux worker:** deletes its own old files in `/tmp`, rotates `/var/log/fuchka/*.log` with `logrotate`, prints a summary |
| `scripts/windows/windows-kitchen.ps1` | **Windows worker:** disk usage, running services, deletes old files in `%TEMP%` |
| `jenkins/Jenkinsfile.two-kitchens` | **Instructions for Jenkins:** the `TARGET` parameter, the parallel stages, the "which kitchen failed" message |

### 3.1 Prepare the Linux kitchen (on the VM)

The app only arrives in Mission 4, so I created its log folder plus some fake logs and old files to clean:

```bash
sudo install -d -o shopagent -g shopagent -m 755 /var/log/fuchka                          # log folder owned by the Jenkins user
sudo -u shopagent bash -c 'seq 1 20000 > /var/log/fuchka/app.log; seq 1 500 > /var/log/fuchka/error.log'
sudo -u shopagent touch -d '10 days ago' /tmp/old-order-{1..5}.txt                         # "old" files to clean up
```

### 3.2 Make sure `accounts-pc` is online

The Windows agent goes offline when its `java -jar agent.jar` window is closed or the PC restarts. To bring it back:

```powershell
cd C:\jenkins-agent
java -jar agent.jar -url http://192.168.56.10:8080/ -secret <agent-secret> -name accounts-pc -webSocket -workDir "C:\jenkins-agent"
```

- Replace the whole `<agent-secret>`, including `<` and `>`, with the real secret from *Nodes → accounts-pc*. PowerShell treats `<` as an operator, so leaving the placeholder in fails with *"The '<' operator is reserved for future use"*.
- Keep the window open. A Scheduled Task (*At startup*, runs as `SYSTEM`) can start the agent automatically instead.

### 3.3 The scripts

**Linux:** [`scripts/linux/linux-kitchen.sh`](scripts/linux/linux-kitchen.sh)
- Deletes files in `/tmp` older than `CLEAN_DAYS` (default 7), but **only files owned by the agent user** (`find -user`) and only on that disk (`-xdev`). It never touches other users' files.
- Rotates `/var/log/fuchka/*.log` with **`logrotate`** (the standard Linux tool), using its own small config and state file, so it works **without root**: keep 5 copies, gzip them, skip empty logs, `copytruncate` (copy the log, then empty it, so the app can keep writing).
- Prints a summary and exits with **1** if the log folder is missing (a clear error instead of a silent pass).

**Windows:** [`scripts/windows/windows-kitchen.ps1`](scripts/windows/windows-kitchen.ps1)
- Disk usage of every local drive (`Win32_LogicalDisk`), the number of running services plus the first 15 (`Get-Service`).
- Deletes files in `%TEMP%` older than `CLEAN_DAYS`. Files locked by running programs are skipped, not treated as errors.

**Test switch:** both scripts fail on purpose when `SIMULATE_FAILURE` is `linux` or `windows`. Jenkins parameters are automatically available to scripts as environment variables.

### 3.4 The pipeline: [`jenkins/Jenkinsfile.two-kitchens`](jenkins/Jenkinsfile.two-kitchens)

| Part | Meaning |
|---|---|
| `agent none` | No default agent: each kitchen picks its own (`linux` / `windows` label) |
| `parameters { choice(TARGET ...) }` | The *Build with Parameters* dropdown: `both`, `linux`, `windows` |
| `parallel { stage('Linux Kitchen') ... stage('Windows Kitchen') ... }` | Both kitchens run **at the same time** on different machines |
| `when { beforeAgent true; expression { params.TARGET in [...] } }` | Skip a kitchen that wasn't chosen, decided **before** an agent is taken |
| `bat 'powershell -NoProfile -ExecutionPolicy Bypass -File ...'` | Run the `.ps1` on Windows. `-File` passes the script's exit code back to Jenkins |
| Stage `post { failure { ... } }` | Prints `>>> LINUX KITCHEN FAILED on shop <<<` (or Windows) inside that kitchen's log |
| Pipeline `post { failure { ... } }` | Prints a final `KITCHEN ALERT: ... FAILED` banner naming the failed kitchen(s) |

- **Parameters appear after the first run.** Jenkins only learns about `parameters { }` once it has read the Jenkinsfile, so build #1 runs with the defaults. After that, the job shows *Build with Parameters*.

### 3.5 The Jenkins job and build #1 (`TARGET=both`)

*New Item → `two-kitchens` → Pipeline → Pipeline script from SCM*: Git, `https://github.com/jubayerdevops/fuchka-express-devops.git`, branch `*/main`, Script Path `jenkins/Jenkinsfile.two-kitchens`.

Build #1: **`Finished: SUCCESS`**, *"All selected kitchens are clean (TARGET=both)"*. The Windows kitchen found 138 running services and deleted **73 temp files older than 7 days (53.3 MB)**, skipping 1 file locked by a running program.

![Build #1 console](screenshots/S3b-console-success.png)

### 📸 S3: `TARGET=both`, the two kitchens in parallel, both green

The *Stages* view shows **Kitchens (2)** splitting into **Linux Kitchen** and **Windows Kitchen**, running side by side. The Linux log: 5 old files deleted from `/tmp`, 2 logs rotated (`app.log.1.gz`, `error.log.1.gz`), running as `shopagent` on `jubayer-shop`.

![S3](screenshots/S3-two-kitchens.png)

**Windows Kitchen log:** disk usage of all drives, 138 running services, temp cleanup.

![Windows kitchen](screenshots/S3c-windows-kitchen.png)

**Post Actions:** the pipeline-level `post { success }` message.

![Post actions](screenshots/S3d-post-actions.png)

### 3.6 Failure test: which kitchen failed?

*Build with Parameters* → `TARGET=both`, `SIMULATE_FAILURE=windows`:

1. The Windows script prints *"SIMULATED FAILURE: the Windows kitchen caught fire on purpose!"* and exits with code 1.
2. The stage-level `post { failure }` prints **`>>> WINDOWS KITCHEN FAILED on accounts-pc - see the Windows Kitchen log above <<<`**.
3. Jenkins reports *"Failed in branch Windows Kitchen"*, while the Linux branch still finishes (parallel branches don't stop each other).
4. The pipeline-level `post { failure }` prints the banner **`KITCHEN ALERT: WINDOWS kitchen (accounts-pc) FAILED`**, and the build ends with `Finished: FAILURE`.

![Failure console](screenshots/S3e-failure-console.png)

![Build #2 failed](screenshots/S3f-failed-build.png)

### ✅ Mission 3 checklist

| Requirement | Where |
|---|---|
| Parameterized pipeline, `TARGET = linux \| windows \| both` | `parameters { choice(...) }` |
| Linux kitchen: clean old files in `/tmp`, rotate app logs, print a summary | `linux-kitchen.sh`, S3 |
| Windows kitchen: disk usage, running services, clean the temp folder | `windows-kitchen.ps1`, S3c |
| `both` → the two kitchens run in a parallel stage | `parallel { }`, S3 |
| A failing script → `post { failure { ... } }` names the kitchen | build #2, S3e |

## Mission 4: Open the Shop 🏪

**Goal:** deploy the 3-tier app (React → Django → Postgres) from Git to `shop`. A GitHub webhook triggers the build on every push. Stages: Checkout → Test → Docker build (tag = git short SHA) → Push to Docker Hub → Deploy over SSH → Health check, with an **automatic rollback** when the health check fails.

### 4.1 Docker Hub credential

Jenkins pushes images to Docker Hub as `jubayer254`, using a **Personal Access Token** instead of the real password: it can be revoked at any time and only works for Docker Hub.

1. hub.docker.com → *Account Settings → Personal access tokens → Generate new token* (description `jenkins`, **Read & Write**).
2. *Jenkins → Manage Jenkins → Credentials → Global → Add Credentials*:

| Field | Value |
|---|---|
| Kind | Username with password |
| Username | `jubayer254` |
| Password | the Docker Hub token |
| ID | `dockerhub` |

- `docker login` on `shop` is **not** needed: Jenkins logs in with the credential when it pushes, and the images are public, so `shop` can pull them without logging in.
- **⚠️ Lesson learned:** I accidentally pasted a token into a chat. A token works like a password, so the fix is to **revoke it on Docker Hub and generate a new one**. Never put a token in chat, screenshots, the repo or on the command line. To test a login safely, run `docker login -u jubayer254` and paste the token at the hidden `Password:` prompt.

### 4.2 Database password credential

Postgres needs a password. It lives **only in Jenkins**, never in Git. *Jenkins → Credentials → Add*: Kind **Secret text**, Secret = any strong password, ID **`db-password`**.

### 4.3 The app: which file does what

```
app/
├── backend/            Django API (gunicorn, port 8000)
│   ├── api/views.py    /api/health/ (runs SELECT 1 on Postgres) and /api/info/ (shop data + visit counter)
│   ├── api/tests.py    3 unit tests, run in the pipeline's Test stage
│   └── Dockerfile      python:3.12-slim, non-root user, runs migrations then gunicorn
├── frontend/           React (Vite) page: shop name, flavor, menu, visits, version
│   ├── nginx.conf      serves the React build; forwards /api/ to the backend container
│   └── Dockerfile      2 stages: node builds the app → nginx serves it (small image)
├── docker-compose.yml  db (postgres:16) + backend + frontend, port 8088 on shop
├── deploy.sh           runs ON shop: deploy <tag> | mark-good <tag> | rollback
└── Jenkinsfile         the pipeline
```

How a request flows: browser → `shop:8088` (nginx) → `/api/...` → `backend:8000` (Django) → `db:5432` (Postgres).

- The image tag is the **git short SHA** (e.g. `a1b2c3d`), so every running version points back to one exact commit.
- The page footer shows that SHA as **Version**, so the browser proves which commit is live.
- Port **8088** is used because 80 and 3000 were already taken on the VM.

**Tested locally before pushing:**
- `DB_ENGINE=sqlite python manage.py test` → 3/3 OK
- `npm run build` → OK
- `bash -n deploy.sh` → OK

### 4.4 The pipeline (`app/Jenkinsfile`)

| Stage | What it does |
|---|---|
| Checkout | `checkout scm`, then `TAG = git rev-parse --short HEAD`; the build is named `#N <sha>` |
| Test | runs the Django tests in a throw-away `python:3.12-slim` container with SQLite (no Postgres needed) |
| Build images | `docker build` for backend and frontend, both tagged `:$TAG` |
| Push to Docker Hub | `withCredentials(dockerhub)` → `docker login --password-stdin` → push → logout |
| Deploy over SSH | copies `docker-compose.yml` and `deploy.sh` to `shop:/home/shopagent/tea-adda`, sends the DB password over SSH **stdin** into `secrets.env` (mode 600), runs `deploy.sh deploy $TAG` |
| Health check | `curl -f http://192.168.56.10:8088/api/health/`, 20 tries × 3 s |
| post success | `deploy.sh mark-good $TAG` saves this SHA in `last_good_tag` |
| post failure | `deploy.sh rollback` restarts the stack on the SHA in `last_good_tag` and waits until it is healthy |

**Why the rollback works:** every good version's images stay on Docker Hub (and on shop). Rolling back simply writes the old `TAG` into `.env` and runs `docker compose up -d` again. No rebuild is needed.

**Secrets:** the Docker Hub token, the SSH key and the DB password only exist inside Jenkins credentials. Jenkins masks them in the logs as `****`. On shop the password sits in `secrets.env` and `.env` with mode 600. Neither file is in Git.

### 4.5 Jenkins job and webhook

1. *New Item* → `tea-adda-deploy` → **Pipeline** → *GitHub project* URL = repo URL → tick **GitHub hook trigger for GITScm polling** → *Pipeline script from SCM* → Git → repo URL → branch `*/main` → Script Path **`app/Jenkinsfile`**.
2. Jenkins runs inside my private network, so GitHub can't reach it. A **Cloudflare quick tunnel** gives it a temporary public HTTPS address:
   ```powershell
   winget install Cloudflare.cloudflared
   cloudflared tunnel --url http://192.168.56.10:8080
   ```
   This prints a `https://<random>.trycloudflare.com` URL.
3. GitHub repo → *Settings → Webhooks → Add webhook*:
   - Payload URL: `https://<random>.trycloudflare.com/github-webhook/` (the trailing `/` matters)
   - Content type: `application/json`
   - Event: just the push event.
   - A green ✔ on *Recent Deliveries* means GitHub reached Jenkins.
4. Push any commit. The build starts by itself and the build page says *Started by GitHub push*.

### 4.6 First deploy: the shop is open (S4)

Problems on the first runs and their fixes:
1. `unauthorized: incorrect username or password` on push: the `dockerhub` credential had the wrong token. I tested the token with `docker login -u jubayer254`, pasting it at the hidden prompt, then saved the same token in Jenkins.
2. `Could not find credentials entry with ID 'db-password'`: I had forgotten that credential. I added it as Secret text.
3. On the first run the rollback crashed because shop had no older version yet. `post { failure }` now rolls back only when `last_good_tag` exists.

http://192.168.56.10:8088 shows the shop name, the flavor, "Made by Jubayer", the menu from Django, a visit counter stored in Postgres, and **Version `db72b8f`**, the git short SHA of the deployed commit:

![S4](screenshots/S4-shop-open.png)

### 4.7 Rollback test (S5)

I broke the backend on purpose: in `app/backend/Dockerfile`, gunicorn binds to `0.0.0.0:9999` instead of `8000`.
- The unit tests still pass and the image still builds and pushes.
- nginx can't reach the backend, so the health check gets **502** 20 times and fails.
- `post { failure }` runs `deploy.sh rollback`, and the previous good SHA comes back up.
- After that I reverted the commit.

**Webhook proof.** GitHub delivered the `push` event through the Cloudflare tunnel to `/github-webhook/`, and Jenkins answered **200**:

![S5a](screenshots/S5a-webhook-delivery.png)

Jenkins started the build by itself, with no click: *"Started by GitHub push by jubayerdevops"*:

![S5b](screenshots/S5b-started-by-github-push.png)

**Gotcha:** my first "break" commit (`de79254`) didn't break anything. The PowerShell `-replace` line never changed the Dockerfile, so the commit only held the README. Build #4 was green and `de79254` became the new last good version. Lesson: run **`git show --stat HEAD`** before pushing, to check the commit really contains what you think.

**The real break** was build #5, `c242c6b`:
1. Test, Build and Push passed; the deploy started the broken backend.
2. Health check: `curl: (22) The requested URL returned error: 502`, 20 times, then **`HEALTH CHECK FAILED for version c242c6b`**.
3. `post { failure }`: **`==> ROLLBACK to last good version de79254`**. Compose recreated the backend and frontend on the old images.
4. **`Healthy after 2 check(s)`** → **`Rollback complete, running de79254`**. The shop was down for about 10 seconds and needed no human.
5. The build is red (correct: the deploy failed), but the shop kept running.

![S5](screenshots/S5-rollback.png)

Finally, `git revert --no-edit HEAD` and push: the webhook built the fixed version, and it went green.

### Mission 4 checklist

| Requirement | Proof |
|---|---|
| 3-tier app (React → Django → Postgres) with my name and flavor | S4 |
| Pipeline: Checkout → Test → Build (tag = git SHA) → Push to Docker Hub → Deploy over SSH → Health check | `app/Jenkinsfile`, S5 |
| Secrets only in Jenkins credentials (`dockerhub`, `shop-ssh`, `db-password`) | §4.1, §4.2, `****` in logs |
| GitHub webhook triggers the build | S5a, S5b |
| Automatic rollback when the health check fails | S5 |

## Mission 5: Eid Rush 🌙
_In progress_

## Mission 6: The Night Watchman 🔦

**Goal:** Zabbix watches both machines and the app, and reports to my phone on Telegram when something breaks. A War Room dashboard shows everything on one screen.

```
 zabbix-agent2 (VM, jubayer-shop) ──active checks──►┐
 zabbix-agent2 (Windows, accounts-pc) ──────────────►├─► zabbix-server :10051 ──► Telegram bot ──► my phone
 web scenarios: /api/health/ and Jenkins /login ────►┘        │
                                                         zabbix-web :8090 (War Room dashboard)
```

### 6.1 Zabbix server (Docker Compose on the VM)

[`zabbix/docker-compose.yml`](zabbix/docker-compose.yml) runs **Zabbix 7.0 LTS** in 3 containers: Postgres, zabbix-server (port 10051) and zabbix-web (port **8090**, because 8080 = Jenkins and 8088 = shop). The DB password lives in `zabbix/.env` (mode 600, git-ignored); only `.env.example` is committed.

```bash
git clone https://github.com/jubayerdevops/fuchka-express-devops.git ~/fuchka
cd ~/fuchka/zabbix && cp .env.example .env && nano .env && chmod 600 .env
sudo docker compose up -d && sudo docker compose ps
```
Log in at http://192.168.56.10:8090 as `Admin` / `zabbix`, then **change the password straight away**.

### 6.2 Zabbix Agent 2 on both machines

**Linux (VM):**
```bash
wget https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.0+ubuntu24.04_all.deb
sudo dpkg -i zabbix-release_latest_7.0+ubuntu24.04_all.deb
sudo apt update && sudo apt install -y zabbix-agent2
# zabbix_agent2.conf: Server=127.0.0.1,172.16.0.0/12,192.168.56.10  ServerActive=192.168.56.10:10051
#                     Hostname=jubayer-shop  HostMetadata=fuchka-linux
sudo systemctl enable --now zabbix-agent2
```
`172.16.0.0/12` is in `Server=` because the server runs in a Docker container, so its checks come from a Docker bridge IP.

**Windows (accounts-pc).** winget doesn't have the agent, so I installed the MSI silently from an **Administrator** PowerShell:
```powershell
Invoke-WebRequest https://cdn.zabbix.com/zabbix/binaries/stable/7.0/7.0.32/zabbix_agent2-7.0.32-windows-amd64-openssl.msi -OutFile zabbix_agent2.msi
msiexec /i zabbix_agent2.msi /qn /l*v zbx-install.log SERVER=192.168.56.10 SERVERACTIVE=192.168.56.10:10051 HOSTNAME=accounts-pc HOSTMETADATA=fuchka-windows
New-NetFirewallRule -DisplayName "Zabbix Agent 2" -Direction Inbound -Protocol TCP -LocalPort 10050 -Action Allow
```
- **Gotcha:** in a normal PowerShell window `/qn` fails *silently*. The log said **Error 1925: insufficient privileges**. Always read the `/l*v` log when a silent install "does nothing".

### 6.3 Auto-registration (hosts add themselves)

Each agent sends `HostMetadata`. In *Alerts → Actions → Autoregistration actions*, two rules turn that into a configured host:

| Action | Condition | Operations |
|---|---|---|
| Fuchka Linux autoregister | Host metadata contains `fuchka-linux` | Add host, add to group *Linux servers*, link *Linux by Zabbix agent active* |
| Fuchka Windows autoregister | Host metadata contains `fuchka-windows` | Add host, add to group *Windows servers*, link *Windows by Zabbix agent active* |

Gotchas:
- In the operation popup the default is "Send message". Switch it to *Add host* and the others.
- Groups must be **chosen** with *Select*; typed text isn't saved.
- The *Windows servers* group doesn't exist in 7.0, so I created it first in *Data collection → Host groups*.
- jubayer-shop registered *before* I added the template operation, and auto-registration doesn't run again for an existing host. I linked the template by hand.
- I unlinked the agent template from the built-in "Zabbix server" host. It pointed at 127.0.0.1 inside the container, where no agent runs, and it duplicated jubayer-shop.

![S8b](screenshots/S8b-zabbix-hosts.png)

### 6.4 What is watched (triggers)

| Alert | How |
|---|---|
| CPU > 80% for 5 min | template trigger *High CPU utilization* (5-minute average); host macro `{$CPU.UTIL.CRIT}=80` on both hosts |
| Disk > 85% | template trigger *Space is critically low*; host macro `{$VFS.FS.PUSED.MAX.CRIT}=85` on both hosts |
| Backend down | web scenario **Tea Adda health**: `GET http://192.168.56.10:8088/api/health/` must return 200, every 30 s. The trigger `last(/jubayer-shop/web.test.fail[Tea Adda health])<>0` has severity **High** |
| Jenkins down | web scenario **Jenkins**: `GET http://192.168.56.10:8080/login` must return 200. The trigger `last(/jubayer-shop/web.test.fail[Jenkins])<>0` has severity **High** |

The health endpoint runs `SELECT 1`, so this check also catches a **dead database**, not only a dead web server.
- **Gotcha:** the trigger references the scenario **by its exact name**. `Incorrect item key "web.test.fail[...]"` means the scenario doesn't exist or is spelled differently.

### 6.5 Telegram alerts

1. **@BotFather** → `/newbot` → token. Send `/start` to the bot, then read the chat ID from `https://api.telegram.org/bot<TOKEN>/getUpdates`.
2. *Alerts → Media types → **Telegram***: `api_token` = token, Enabled. The **Test** popup needs fake values (`event_source=0`, `event_value=1`, severities…), otherwise it fails with `Incorrect "event_source"`. In Zabbix 7.0 the recipient field is named `api_chat_id`.
3. *Users → Admin → **Media***: Telegram, Send to = chat ID. Then click **Update** on the user form, or nothing is saved.
4. *Alerts → Actions → Trigger actions → **Report problems to Zabbix administrators** → Enabled*. It ships **disabled**.

![S8c](screenshots/S8c-telegram-test.png)

**Debugging "no Telegram message".** *Reports → **Action log*** shows every send attempt and its error. Mine showed:
1. no rows, because the action was disabled
2. **"No media defined for user"**, because the media wasn't saved on Admin

Also: Zabbix only notifies when a problem **starts**. Restarting the backend for 16 s didn't close the old problem, because the web check runs every 30 s, so no new alert was sent. You have to wait for **RESOLVED** before testing again.

**Security:** the bot token is a password. It showed up in a screenshot, so I revoked it with BotFather `/revoke` and saved the new one only in Zabbix.

### 6.6 Real alert test (S8)

I stopped the backend on purpose:

![S8d](screenshots/S8d-terminal-stop-backend.png)

| Event | Time (Dhaka) |
|---|---|
| `docker stop tea-adda-backend-1` | 04:38:52 |
| Zabbix problem *Tea Adda backend DOWN* started | 04:39:01 (Telegram shows UTC 22:39:01, because the server container runs in UTC) |
| Telegram message on my phone | 04:39 |

**Detection took about 9 seconds.**

![S8](screenshots/S8-telegram-alert.png)

![S8e](screenshots/S8e-zabbix-problems.png)

### 6.7 War Room dashboard (S9)

*Dashboards → Create dashboard* `Fuchka War Room`:

| Widget | Shows |
|---|---|
| Problems *Active incidents* | open problems of Warning severity and above |
| Graph *CPU utilization* | accounts-pc and jubayer-shop, one data set each (host pattern + item pattern) |
| Graph *Disk used %* | `*Space utilization*` on both hosts |
| Item value *Tea Adda health* / *Jenkins* | `web.test.fail`: 0 = OK, anything else = the failed step |
| Host availability | agents up/down |
| Clock | Dhaka time |

During the outage the dashboard shows it all at once:
- **Tea Adda health = 1**, meaning step 1 (`/api/health/`) is failing
- **Jenkins = 0**, OK
- **Tea Adda backend DOWN** in Active incidents
- CPU of both hosts, disk at about 62%, both agents available

![S9](screenshots/S9-war-room.png)

**Lesson:** I forgot to restart the backend after the S8 test, so the shop stayed down for **5 hours**. Zabbix kept showing the problem the whole time, but **alerting is not the same as fixing**. That is exactly the gap Mission 7 measures: MTTD (time to detect) vs MTTR (time to recover).

### Mission 6 checklist

| Requirement | Proof |
|---|---|
| Zabbix server + web (Docker) | §6.1 |
| Agent 2 on Linux and Windows, auto-registered | S8b |
| Triggers: CPU > 80% for 5 min, disk > 85%, backend down, Jenkins down | §6.4 |
| Telegram alerts | S8c, S8 |
| War Room dashboard | S9 |

## Mission 7: Chaos Night 🐒
_In progress_

## Mission 8: Postmortem 📝
_In progress_
