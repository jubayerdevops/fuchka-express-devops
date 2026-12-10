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
| 5 | Eid Rush | 15 | ✅ Done |
| 6 | The Night Watchman | 15 | ✅ Done |
| 7 | Chaos Night | 10 | ✅ Done |
| 8 | Postmortem | 10 | ✅ Done |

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

**Goal:** on Eid the crowd doubles, so Jenkins **opens extra stalls (EC2 servers) with Terraform**, with a human approval before anything is created. When Eid is over, a second pipeline **destroys everything**, but only after an explicit `CONFIRM=destroy`.

> **No AWS account available** (console access lost, CLI key invalid). Instead of skipping the mission I run an **AWS emulator, [moto](https://github.com/getmoto/moto)**, in Docker on the shop VM at `http://192.168.56.10:4566`. It speaks the real AWS APIs (EC2, S3, DynamoDB). The Terraform code is **normal AWS code**: set `aws_endpoint = ""` and remove the `endpoints` block from the backend, and the same code runs against real AWS. The only thing emulated is the cloud, not the workflow.

### 5.1 Files

| File | Role |
|---|---|
| [`terraform/versions.tf`](terraform/versions.tf) | AWS provider `~> 5.0` + **S3 backend** (state in bucket `fuchka-express-tfstate`) with **DynamoDB locking** (table `fuchka-express-tf-locks`) |
| [`terraform/main.tf`](terraform/main.tf) | Security group (80 for customers, 22 from the lab only, 10050 from Zabbix) + `count = var.stall_count` EC2 instances. `default_tags` puts **`Owner = jubayerdevops`** on everything |
| [`terraform/user_data.sh.tftpl`](terraform/user_data.sh.tftpl) | First-boot script: installs **Zabbix Agent 2** with `HostMetadata=fuchka-linux`, so new stalls auto-register in the Night Watchman (Mission 6) |
| [`terraform/variables.tf`](terraform/variables.tf), [`outputs.tf`](terraform/outputs.tf) | Inputs, with validation of 1–5 stalls; outputs for instance IDs and IPs |
| [`scripts/linux/tf.sh`](scripts/linux/tf.sh) | Runs `hashicorp/terraform:1.9.8` in Docker as the agent user, so nothing needs installing on the agent |
| [`scripts/linux/aws.sh`](scripts/linux/aws.sh) | The AWS CLI in Docker, pointed at the emulator |
| [`scripts/linux/aws-emulator.sh`](scripts/linux/aws-emulator.sh) | Starts moto if needed and creates the state bucket (versioned) + lock table. Idempotent |
| [`jenkins/Jenkinsfile.eid-rush`](jenkins/Jenkinsfile.eid-rush) | fmt → init → validate → plan → **input approval** → apply → verify |
| [`jenkins/Jenkinsfile.eid-over`](jenkins/Jenkinsfile.eid-over) | Safety check `CONFIRM == 'destroy'` → init → show → destroy → **proof that nothing is left** |

**Why remote state + locking?**
- `eid-rush` and `eid-over` are **different jobs with different workspaces**. A local `terraform.tfstate` would sit in the first job's workspace, and `eid-over` wouldn't know what exists.
- With the state in S3, both jobs see the same truth.
- The DynamoDB lock stops two runs from changing the infrastructure at the same time.

**AWS credentials** live in two Jenkins credentials, `aws-access-key-id` and `aws-secret-access-key` (Secret text). They're loaded with `credentials()` in the `environment {}` block and are `****` in the log. No keys in the repo, and `*.tfstate`, `*.tfvars` and `tfplan` are git-ignored.

### 5.2 Tested locally before pushing

I ran moto locally (`pip install "moto[server]"`) with Terraform 1.9.8: fmt ✔ → init (S3 + DynamoDB) ✔ → validate ✔ → plan → apply: **3 added** (SG + 2 stalls tagged `Owner=jubayerdevops`, state object `eid-rush/terraform.tfstate` in S3) → destroy: **3 destroyed**, `state list` empty, **0 alive instances**.

Bug found by that test: AWS rejects `>` in security group rule descriptions (`"Zabbix server -> agent"` failed at plan). It became `"Zabbix server to agent"`.

### 5.3 Run it

1. Jenkins credentials (Secret text): `aws-access-key-id` and `aws-secret-access-key`. For the emulator any value works; for real AWS use an IAM user's keys.
2. Job `eid-rush`, Pipeline from SCM, Script Path `jenkins/Jenkinsfile.eid-rush` → **Build with Parameters** (STALLS=2) → review the plan → click **Apply** at the approval step.
3. Job `eid-over`, Script Path `jenkins/Jenkinsfile.eid-over` → Build with `CONFIRM=destroy`.

### 5.4 Eid Rush: plan, approval, apply (S6)

Build #1 of `eid-rush`:
- **AWS + state backend:** moto started; the bucket (versioned) and the lock table were created.
- fmt ✔, init ✔ (S3 backend), validate ✔.
- **plan:** `Plan: 3 to add, 0 to change, 0 to destroy`. Every resource gets `tags_all` with **Owner = jubayerdevops**, Project, Event and ManagedBy.
- **Approval:** the pipeline **stopped and waited** (`Open 2 Eid Rush stall(s)? ... Apply or Abort`). Nothing was created until I clicked **Apply**.

![S6](screenshots/S6-eid-rush-approval.png)

- **apply:** 2 stalls + 1 security group. Outputs: instance IDs and private IPs.
- **Verify in AWS:**
  - `eid-stall-1` and `eid-stall-2` are **running** (t3.micro)
  - the state file `eid-rush/terraform.tfstate` is in S3
  - the DynamoDB lock table holds the state's `-md5` digest, which proves the lock table is in use

![S6b](screenshots/S6b-eid-rush-verify.png)

### 5.5 Eid is over: destroy with proof (S7)

`eid-over` has a guard rail:
- Build #1 ran with an empty `CONFIRM` and **stopped at the Safety check** (*"Refusing to destroy: CONFIRM is '', it must be exactly 'destroy'"*). A misclick can't delete production.
- Build #2 ran with `CONFIRM=destroy`:
  1. init used the **same remote state from S3**, even though this is a different job and workspace.
  2. `state list` showed the 3 resources.
  3. `plan -destroy` → apply.
  4. **Proof: nothing left:**

| Check | Result |
|---|---|
| `whoami && hostname && date` | `shopagent` · `jubayer-shop` · Thu Dec 10 10:40:49 +06 2026 |
| Resources in Terraform state | **0** |
| EC2 instances tagged `Owner=jubayerdevops` still alive | **0** |
| `eid-stall-1`, `eid-stall-2` | **terminated** |
| Result | `EID IS OVER: all stalls closed, nothing left running` → SUCCESS |

![S7](screenshots/S7-eid-over-destroy-proof.png)

**The proof stage fails the build** if anything is left in the state or still running. "Destroy finished" is not trusted on its own; the cloud is checked afterwards.

### Mission 5 checklist

| Requirement | Proof |
|---|---|
| Terraform: fmt, validate, plan, **input approval**, apply | S6 |
| Security group + EC2 tagged `Owner=jubayerdevops`, user_data installs the Zabbix agent | S6, `main.tf`, `user_data.sh.tftpl` |
| Remote state in S3 with **DynamoDB locking** | S6b |
| AWS credentials only from Jenkins | `credentials()` in both Jenkinsfiles |
| `eid-over` destroy only with `CONFIRM=destroy` | §5.5 |
| Destroy proof | **S7** |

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

**Goal:** break the shop on purpose, let the monitoring catch it, fix it, and **measure** how fast:
- **MTTD (Mean Time To Detect):** chaos started → Zabbix problem opened.
- **MTTR (Mean Time To Recover):** chaos started → Zabbix problem resolved, i.e. the service is back.

### 7.1 Files

| File | Role |
|---|---|
| [`jenkins/Jenkinsfile.chaos-monkey`](jenkins/Jenkinsfile.chaos-monkey) | Parameter `CHAOS`, stages Pre-flight → Unleash the monkey → Verify the shop, `post { always }` safety net |
| [`scripts/linux/chaos_monkey.py`](scripts/linux/chaos_monkey.py) | Injects chaos, polls the **Zabbix API** every 5 s, heals, computes MTTD/MTTR, writes `chaos-report.md` |

| `CHAOS` | What it breaks | Zabbix trigger that should catch it |
|---|---|---|
| `stop-backend` | `docker stop tea-adda-backend-1` | Tea Adda backend DOWN (web scenario, 30 s) |
| `cpu-stress` | `nice -n 19 stress-ng --cpu 0 --cpu-load 95` | Linux: High CPU utilization (> 80 % for 5 min) |
| `fill-disk` | `fallocate` fills `/` to 88 % | FS [/]: Space is critically low (> 85 %) |

**Design choices:**
- **Times come from Zabbix itself** (`problem.get`: `clock` = detected, `r_clock` = resolved), not from guesses. The API is called with a **Zabbix API token**, kept in the Jenkins credential `zabbix-api-token` (Secret text) and masked in the log.
- **Pre-flight refuses** to start if the same problem is already open. Chaos needs a healthy baseline, or the numbers are meaningless.
- `HEAL_DELAY` (default 30 s) simulates the on-call engineer: the Telegram alert arrives → they react → they fix it.
- **Safety net:** `post { always }` restarts the backend, kills stress-ng and deletes the fill file, so a crashed pipeline can never leave the shop broken.
- `stress-ng` runs with `nice -n 19` and `--cpu-load 95`. In Mission 2, a plain `stress-ng --cpu 4` **froze the whole VM**.

### 7.2 Run it

1. Zabbix → *Users → API tokens → Create* (`jenkins-chaos`, user Admin), then a Jenkins credential `zabbix-api-token`.
2. Create the job `chaos-monkey` → Pipeline from SCM → Script Path `jenkins/Jenkinsfile.chaos-monkey`.
3. The first build fails with `usage: ...` because `CHAOS` is empty. A job learns its parameters on its **first run**, which is normal.
4. **Build with Parameters** → `CHAOS=stop-backend`.

### 7.3 Result (S10)

| Step | Time (Dhaka) |
|---|---|
| Chaos injected (`docker stop`) | 10:17:34 |
| Zabbix problem started, Telegram alert | 10:18:01 |
| Fix applied (`docker start`) | 10:18:35 |
| Zabbix problem resolved, Telegram "Resolved in 1m 0s" | 10:19:01 |

| Metric | Value |
|---|---|
| **MTTD** | **27 s** |
| **MTTR** | **87 s** (including 30 s simulated reaction time) |

![S10](screenshots/S10-chaos-mttd-mttr.png)

![S10b](screenshots/S10b-chaos-telegram.png)

**Why 27 s and not instant?** The web scenario runs every **30 s**, so the detection time is somewhere between 0 and 30 s plus a few seconds of processing. In the Mission 6 test it was 9 s; here it was 27 s, which is just where in the 30 s cycle the failure landed. To detect faster, check more often, at the cost of more load.

**Why the CPU and disk scenarios are slower:** their template triggers use `min(...,5m)`, so the condition must hold for **5 minutes**. That gives an MTTD of about 5–6 minutes, on purpose, so a short spike doesn't page anyone at 3 AM. There is always a **trade-off between fast detection and alert fatigue**.

## Mission 8: Postmortem 📝

### 8.1 Architecture

```mermaid
flowchart LR
    dev[Jubayer<br/>git push] --> gh[GitHub<br/>fuchka-express-devops]
    gh -- webhook --> cf[Cloudflare<br/>quick tunnel]
    cf --> jc

    subgraph VM["Ubuntu VM: jubayer-shop (192.168.56.10)"]
        jc[Jenkins controller :8080]
        shop[shop agent<br/>label linux]
        subgraph app["Tea Adda (Docker Compose)"]
            fe[React + nginx :8088] --> be[Django + gunicorn :8000] --> db[(Postgres 16)]
        end
        subgraph zbx["Zabbix 7.0 (Docker Compose)"]
            zs[zabbix-server :10051]
            zw[zabbix-web :8090]
        end
        za1[zabbix-agent2]
    end

    subgraph WIN["Windows 11: accounts-pc"]
        acc[accounts-pc agent<br/>label windows]
        za2[zabbix-agent2]
        jw[Jenkins MSI :8081]
    end

    jc -- SSH --> shop
    acc -- WebSocket --> jc
    jc -- push images --> hub[Docker Hub<br/>jubayer254/tea-adda-*]
    hub -- pull --> app
    shop -- deploy.sh over SSH --> app
    za1 --> zs
    za2 --> zs
    zs -- web checks --> fe
    zs -- web checks --> jc
    zs -- alerts --> tg[Telegram bot<br/>Fuchka Night Watchman]
    jc -. chaos-monkey: Zabbix API .-> zw
```

### 8.2 Incident postmortem: "The shop was closed for 5 hours"

| | |
|---|---|
| **Date** | 2026-12-10 |
| **Severity** | High: customers could not load the menu (`/api/info/` returned 502) |
| **Duration** | 04:39 → 10:09 (Dhaka), about **5 h 30 min** |
| **Detected by** | Zabbix web scenario *Tea Adda health* → trigger **Tea Adda backend DOWN** → Telegram |
| **MTTD** | about **9 s** |
| **MTTR** | about **5 h 30 min** |

**Timeline (Dhaka time):**

| Time | Event |
|---|---|
| 04:38:52 | I ran `docker stop tea-adda-backend-1` for the Mission 6 alert test (S8) |
| 04:39:01 | Zabbix opened *Tea Adda backend DOWN* (High) and sent a Telegram alert |
| 04:39 → 10:0x | I moved on to building the dashboard and **forgot to start the backend**. The alert stayed open and the War Room showed `Tea Adda health = 1` the whole time |
| 10:0x | While taking the S9 screenshot I saw the incident duration was **5h 10m+** |
| ~10:09 | `docker start tea-adda-backend-1`; Zabbix resolved the problem and Telegram said *"Resolved in 5h 37m"* |

**Root cause:** a manual test step (stop the backend) had no matching undo step, and nothing *forced* the undo. A test that leaves production broken is an incident.

**What went well:**
- Detection was nearly instant (9 s), and the alert reached my phone.
- The problem stayed visible on the dashboard until it was fixed: no silent failure.

**What went wrong:**
- The alert was **acknowledged by nobody** and **escalated to nobody**. One Telegram message at 04:39, then silence.
- The same Telegram chat was full of **noise** from Windows services (Google Updater, Brave, AMD) and Wi-Fi speed changes. The important alert drowned among unimportant ones: **alert fatigue**.

**Action items (and what I already did):**

| # | Action | Status |
|---|---|---|
| 1 | Run chaos tests only through the `chaos-monkey` pipeline, whose `post { always }` **always heals**, even when the build crashes | ✅ Done (Mission 7) |
| 2 | Pre-flight in chaos-monkey refuses to start while the same problem is still open | ✅ Done |
| 3 | Add **escalation** to the Zabbix action: if not acknowledged within 15 min, send again (operation step 2, 15 m) | ⏳ To do |
| 4 | Filter noise: send to Telegram only severity ≥ Warning, and disable Windows service triggers for desktop apps such as updaters | ⏳ To do |
| 5 | Add **automatic remediation** for the backend: `restart: unless-stopped` covers crashes, but not a manual `docker stop`. A Zabbix action could run `docker start` | 💡 Idea |

### 8.3 Other incidents during the build (short)

| Problem | Root cause | Fix / lesson |
|---|---|---|
| VM froze during the Mission 2 stress test | `stress-ng --cpu 4` on 4 vCPUs starved everything | Use `nice -n 19` and `--cpu-load` |
| Push to Docker Hub: `unauthorized` | Wrong token in the Jenkins credential | Test with `docker login` at the hidden prompt, then paste the same token |
| The "broken" commit didn't break anything | The PowerShell `-replace` didn't change the file; the commit held only the README | Always run `git show --stat HEAD` before pushing |
| The Zabbix Windows agent install did nothing | Not an Administrator → MSI Error 1925, silent with `/qn` | Read the `/l*v` log |
| No Telegram alerts | The action ships **disabled**, and no media was saved on the user | *Reports → Action log* shows the real reason |
| Secrets pasted in chat or screenshots (Docker token, bot token) | Copying in a hurry | Revoke and regenerate; secrets live only in Jenkins and Zabbix |

### 8.4 What I learned

| Topic | What I learned |
|---|---|
| Jenkins controller + agents | The controller only schedules. Work runs on agents chosen by **label**. SSH agents are pulled by the controller; inbound (WebSocket) agents connect from behind NAT |
| Pipeline as Code | The Jenkinsfile lives in Git, so the pipeline has history, review and rollback like any code |
| `returnStatus` + `unstable()` | A pipeline can be green, yellow or red. Not every problem should fail the build |
| Parallel stages | Linux and Windows kitchens run at the same time; `post` in each stage tells *which* one failed |
| Image tag = git SHA | Every running version maps to an exact commit, and rollback is just "run the old tag" |
| Health check + automatic rollback | Deploying is not done until the app *answers*. A failed check automatically restores the last good version |
| Secrets | Credentials only in Jenkins and Zabbix, passed via `withCredentials`/stdin and masked in logs. Never in Git, chat or screenshots |
| Webhooks | Push-based triggers beat polling. Private servers need a tunnel to be reachable |
| Zabbix | Agents + auto-registration + templates + macros give a lot of monitoring for very little config. Web scenarios test the app as a user does |
| Alerting | Detection (MTTD) is cheap; **recovery (MTTR) needs a human or automation**. Too many alerts are as bad as none |
| Chaos engineering | Break things on purpose, in a controlled way, with an automatic undo, and *measure* the result |
| Debugging | Read the log the tool already writes (MSI log, Zabbix Action log, Jenkins console) before guessing |
